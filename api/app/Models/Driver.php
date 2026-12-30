<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class Driver extends Authenticatable
{
    use HasApiTokens, HasFactory, SoftDeletes;

    protected $fillable = ['name', 'phone', 'address', 'car_type', 'login_phone', 'password', 'vehicle_model', 'registration', 'archived_registration', 'enabled', 'registration_pending', 'profile_photo_path', 'registration_rejected_at', 'registration_rejection_reason'];

    protected $hidden = ['password', 'login_phone', 'profile_photo_path', 'archived_registration'];

    protected $appends = ['has_password', 'has_profile_photo'];

    public function getRegistrationAttribute(?string $value): ?string
    {
        return $value ?? ($this->attributes['archived_registration'] ?? null);
    }

    public function getHasProfilePhotoAttribute(): bool
    {
        return filled($this->profile_photo_path);
    }

    protected static function booted(): void
    {
        static::created(function (Driver $driver) {
            $driver->wallet()->create(['currency' => 'MMK']);
        });
    }

    public function getHasPasswordAttribute(): bool
    {
        return $this->password !== null;
    }

    public static function normalizePhone(string $phone): string
    {
        $digits = preg_replace('/\\D/', '', $phone) ?? '';

        return str_starts_with($digits, '09') ? '95'.substr($digits, 1) : $digits;
    }

    protected function casts(): array
    {
        return ['enabled' => 'boolean', 'registration_pending' => 'boolean', 'registration_rejected_at' => 'datetime'];
    }

    public function trips(): HasMany
    {
        return $this->hasMany(Trip::class);
    }

    public function activeTrips(): HasMany
    {
        return $this->hasMany(ActiveTrip::class);
    }

    public function wallet(): HasOne
    {
        return $this->hasOne(DriverWallet::class);
    }
}
