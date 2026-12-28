<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class FareTimeRule extends Model
{
    protected $fillable = ['name', 'start_minute', 'end_minute', 'amount', 'enabled'];

    protected function casts(): array
    {
        return ['start_minute' => 'integer', 'end_minute' => 'integer', 'amount' => 'integer', 'enabled' => 'boolean'];
    }

    public static function applies(array $rule, int $start, int $end): bool
    {
        // Myanmar time is UTC+06:30 and has no daylight saving changes.
        $local = $start + 23400;
        $day = intdiv($local, 86400) * 86400;
        $window = $day + $rule['start_minute'] * 60;
        if ($window > $local) {
            $window -= 86400;
        }
        $length = (($rule['end_minute'] - $rule['start_minute'] + 1440) % 1440) * 60;

        return $local < $window + $length || $end + 23400 >= $window + 86400;
    }
}
