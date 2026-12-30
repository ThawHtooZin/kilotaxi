<?php

namespace App\Services;

use App\Models\ActiveTrip;
use App\Models\ChargeEvent;
use Carbon\CarbonImmutable;

class TripChargeService
{
    public function authorize(ActiveTrip $trip, array $event): void
    {
        if ($event['type'] === 'one_drop') {
            abort_unless($event['label'] === 'OneDrop'
                && (int) $event['amount_mmk'] === (int) ($trip->fare_snapshot['one_drop_mmk'] ?? -1), 422, 'Unauthorized OneDrop charge.');

            return;
        }

        $allowed = collect($trip->authorized_charges)->contains(
            fn (array $charge): bool => $charge['label'] !== 'OneDrop'
                && $charge['label'] === $event['label']
                && (int) $charge['amount'] === (int) $event['amount_mmk']
        );
        abort_unless($allowed, 422, 'Unauthorized extra charge.');
    }

    public function matches(ChargeEvent $stored, array $event): bool
    {
        $sameTime = $stored->occurred_at->timestamp === CarbonImmutable::parse($event['occurred_at'])->timestamp;
        $sameCoordinate = static fn ($a, $b): bool => $a === null || $b === null
            ? $a === $b : abs((float) $a - (float) $b) < 0.0000001;

        return $stored->type === $event['type'] && $stored->label === $event['label']
            && $stored->amount_mmk === (int) $event['amount_mmk']
            && $stored->fix_status === $event['fix_status'] && $sameTime
            && $sameCoordinate($stored->latitude, $event['latitude'] ?? null)
            && $sameCoordinate($stored->longitude, $event['longitude'] ?? null);
    }

    public function verifyReplay(ActiveTrip $trip, array $events): void
    {
        $stored = $trip->charges()->get()->keyBy('event_id');
        abort_unless($stored->count() === count($events), 409, 'Conflicting charge events.');
        foreach ($events as $event) {
            $record = $stored->get($event['event_id']);
            abort_unless($record && $this->matches($record, $event), 409, 'Conflicting charge event.');
        }
    }

    public function reconcile(ActiveTrip $trip, array $extras): void
    {
        $expected = $trip->charges()->get(['label', 'amount_mmk'])
            ->map(fn ($event) => $event->label.':'.$event->amount_mmk)->countBy()->sortKeys()->all();
        $actual = collect($extras)
            ->map(fn ($event) => ($event['label'] ?? '').':'.($event['amount'] ?? ''))->countBy()->sortKeys()->all();
        abort_unless($expected == $actual, 422, 'Charge events do not match the trip extras.');
    }
}
