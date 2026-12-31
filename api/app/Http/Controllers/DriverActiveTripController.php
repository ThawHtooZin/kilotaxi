<?php

namespace App\Http\Controllers;

use App\Models\ActiveTrip;
use App\Models\Trip;
use App\Services\ActiveTripService;
use App\Services\TripChargeService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DriverActiveTripController extends Controller
{
    public function __construct(private ActiveTripService $trips, private TripChargeService $charges) {}

    public function start(Request $request): JsonResponse
    {
        $data = $request->validate([
            'client_id' => ['required', 'uuid'], 'departed_at' => ['required', 'date'],
            'fare_authorization' => ['required', 'string', 'max:1000000'],
        ]);
        $trip = $this->trips->start($request->user(), $data);

        return response()->json(['id' => $trip->id, 'status' => $trip->status]);
    }

    public function recordedSamples(Request $request, string $clientId): JsonResponse
    {
        $trip = $request->user()->activeTrips()->where('client_id', $clientId)->firstOrFail();
        abort_if($trip->trip_id !== null && $trip->trip()->onlyTrashed()->exists(), 404);
        $data = $request->validate(['after' => ['sometimes', 'date']]);
        $samples = $trip->samples()->when(isset($data['after']), fn ($query) => $query->where('recorded_at', '>=', Carbon::parse($data['after'])->utc()->format('Y-m-d H:i:s')))
            ->orderBy('sequence')->get(['sequence', 'latitude', 'longitude', 'accuracy_m', 'recorded_at']);

        return response()->json(['samples' => $samples]);
    }

    public function samples(Request $request, string $clientId): JsonResponse
    {
        $trip = $request->user()->activeTrips()->where('client_id', $clientId)->firstOrFail();
        $data = $request->validate($this->trips->batchRules());
        $this->trips->ingest($trip, $data['samples'] ?? [], $data['charge_events'] ?? [], $data['replace_events'] ?? false);

        return response()->json(['ok' => true]);
    }

    public function finish(Request $request, string $clientId, DriverFleetController $fleet): JsonResponse
    {
        abort_unless($request->input('client_id') === $clientId, 422);
        $trip = $request->user()->activeTrips()->where('client_id', $clientId)->firstOrFail();
        $batch = $request->validate($this->trips->batchRules());

        return DB::transaction(function () use ($trip, $batch, $request, $fleet) {
            $trip = ActiveTrip::lockForUpdate()->findOrFail($trip->id);
            abort_unless($trip->fare_snapshot == $request->input('fare_snapshot'), 422, 'Fare snapshot differs from departure.');
            if ($trip->status === 'active') {
                $this->trips->ingest($trip, $batch['samples'] ?? [], $batch['charge_events'] ?? [], $batch['replace_events'] ?? false);
                $this->charges->reconcile($trip, $request->input('extras', []));
            } else {
                $this->charges->verifyReplay($trip, $batch['charge_events'] ?? []);
            }
            $response = $fleet->submitTrip($request);
            if ($response->isSuccessful() && $trip->status === 'active') {
                $completed = Trip::withTrashed()->findOrFail($response->getData(true)['id']);
                if (! $completed->trashed()) {
                    $this->trips->finalizeRoute($trip, $completed);
                }
                $trip->update(['status' => 'ended', 'ended_at' => now(), 'trip_id' => $completed->id]);
            }

            return $response;
        });
    }
}
