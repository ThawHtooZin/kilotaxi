<?php

namespace App\Http\Controllers;

use App\Models\ActiveTrip;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminLiveTripController extends Controller
{
    public function index(): JsonResponse
    {
        $trips = ActiveTrip::where('status', 'active')->whereNotNull('driver_id')
            ->with('driver:id,name,vehicle_model,registration,profile_photo_path')
            ->get()->map(function (ActiveTrip $trip): array {
                $last = $trip->samples()->orderByDesc('sequence')->first();

                return ['id' => $trip->id, 'client_id' => $trip->client_id, 'driver' => $trip->driver,
                    'started_at' => $trip->started_at, 'last_received_at' => $trip->last_received_at,
                    'stale' => ! $trip->last_received_at || $trip->last_received_at->lt(now()->subSeconds(15)),
                    'last_sample' => $last];
            });

        return response()->json($trips);
    }

    public function route(Request $request, ActiveTrip $activeTrip): JsonResponse
    {
        abort_if($activeTrip->trip_id !== null && $activeTrip->trip()->onlyTrashed()->exists(), 404);
        $data = $request->validate(['after' => ['sometimes', 'integer', 'min:0']]);
        $samples = $activeTrip->samples()->when(isset($data['after']), fn ($query) => $query->where('sequence', '>', $data['after']))
            ->orderBy('sequence')->get();

        return response()->json(['samples' => $samples, 'charge_events' => $activeTrip->charges()->orderBy('occurred_at')->get()]);
    }
}
