<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Http\Events\RequestHandled;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use PDOException;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

class MeasureRequests
{
    private const ATTRIBUTE = 'request_performance';

    /**
     * Handle an incoming request.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        if (config('logging.request_performance')) {
            $request->attributes->set(self::ATTRIBUTE, [
                'started' => hrtime(true),
                'cpu_us' => $this->cpuMicroseconds(),
                'db_queries' => 0,
                'db_ms' => 0.0,
            ]);
        }

        return $next($request);
    }

    public function recordQuery(QueryExecuted $event): void
    {
        $attributes = app('request')->attributes;
        $metrics = $attributes->get(self::ATTRIBUTE);
        if ($metrics !== null) {
            $metrics['db_queries']++;
            $metrics['db_ms'] += $event->time ?? 0;
            $attributes->set(self::ATTRIBUTE, $metrics);
        }
    }

    public function recordResponse(RequestHandled $event): void
    {
        $request = $event->request;
        $metrics = $request->attributes->get(self::ATTRIBUTE);
        if ($metrics === null) {
            return;
        }

        $request->attributes->remove(self::ATTRIBUTE);
        $response = $event->response;
        $route = $request->route();
        $content = $response->getContent();
        $cpuMicroseconds = $this->cpuMicroseconds();
        $error = $response->exception ?? null;
        $requestId = $request->server->get('KILO_REQUEST_ID');
        $requestBytes = $request->server->get('CONTENT_LENGTH');
        $responseBytes = $response->headers->get('Content-Length');
        $input = $request->isJson() ? $request->json()->all() : [];

        try {
            Log::channel('request_performance')->info('http_request', [
                'request_id' => is_string($requestId) && ctype_xdigit($requestId) && strlen($requestId) === 32 ? $requestId : null,
                'method' => $request->getMethod(),
                'route' => $route?->uri() ?? '(unmatched)',
                'status' => $response->getStatusCode(),
                'wall_ms' => round((hrtime(true) - $metrics['started']) / 1e6, 2),
                'cpu_ms' => $cpuMicroseconds !== null && $metrics['cpu_us'] !== null
                    ? round(($cpuMicroseconds - $metrics['cpu_us']) / 1000, 2) : null,
                'php_peak_bytes' => memory_get_peak_usage(true),
                'request_body_bytes' => is_numeric($requestBytes) ? (int) $requestBytes : null,
                'response_body_bytes' => is_numeric($responseBytes) ? (int) $responseBytes : (is_string($content) ? strlen($content) : null),
                'db_queries' => $metrics['db_queries'],
                'db_ms' => round($metrics['db_ms'], 2),
                'sqlite_busy' => $error instanceof PDOException
                    && config('database.default') === 'sqlite'
                    && in_array(((int) ($error->errorInfo[1] ?? 0)) & 255, [5, 6], true),
                'samples' => $this->countItems($input['samples'] ?? null),
                'route_points' => $this->countItems($input['route_points'] ?? null),
                'charge_events' => $this->countItems($input['charge_events'] ?? null),
            ]);
        } catch (Throwable) {
            error_log('KiloTaxi request performance log could not be written.');
        }
    }

    private function countItems(mixed $value): ?int
    {
        return is_array($value) ? count($value) : null;
    }

    private function cpuMicroseconds(): ?int
    {
        if (! function_exists('getrusage') || ($usage = getrusage()) === false) {
            return null;
        }

        return ($usage['ru_utime.tv_sec'] + $usage['ru_stime.tv_sec']) * 1_000_000
            + $usage['ru_utime.tv_usec'] + $usage['ru_stime.tv_usec'];
    }
}
