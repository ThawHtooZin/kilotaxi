<?php

namespace App\Http\Middleware;

use App\Models\Driver;
use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class FleetAccess
{
    public function handle(Request $request, Closure $next, string $role): Response
    {
        $user = $request->user();
        $allowed = $request->bearerToken() && match ($role) {
            'admin' => $user instanceof User && $user->is_admin && $user->admin_enabled && $user->tokenCan('admin'),
            'driver' => $user instanceof Driver && $user->enabled && $user->tokenCan('driver'),
            default => false,
        };

        abort_unless($allowed, 403);

        return $next($request);
    }
}
