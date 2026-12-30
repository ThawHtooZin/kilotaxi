<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class FleetAuthController extends Controller
{
    public function registerDriver(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'phone' => ['required', 'string', 'max:40', 'regex:/^[+0-9 ()-]+$/'],
            'password' => ['required', 'string', 'min:8', 'max:128', 'confirmed'],
            'address' => ['required', 'string', 'max:255'],
            'car_type' => ['required', Rule::in(['EV', 'Gas', 'Oil'])],
            'vehicle_model' => ['required', 'string', 'max:255'],
            'registration' => ['required', 'string', 'max:40', Rule::unique('drivers')],
            'profile_photo' => DriverPhotoController::rules(),
        ], [
            'registration.unique' => 'This vehicle registration is already in use. Contact your admin to check existing or rejected registrations.',
        ]);
        $phone = Driver::normalizePhone($data['phone']);
        validator(['phone' => $phone], [
            'phone' => ['required', 'digits_between:7,15', Rule::unique('drivers', 'login_phone')],
        ])->validate();

        $path = $request->file('profile_photo')->store('driver-photos', 'local');
        abort_unless($path, 500, 'Could not save the profile photo.');
        try {
            Driver::create([
                'name' => trim($data['name']),
                'phone' => $data['phone'],
                'login_phone' => $phone,
                'password' => Hash::make($data['password']),
                'address' => $data['address'],
                'car_type' => $data['car_type'],
                'vehicle_model' => $data['vehicle_model'] ?? null,
                'registration' => $data['registration'] ?? null,
                'enabled' => false,
                'registration_pending' => true,
                'profile_photo_path' => $path,
            ]);
        } catch (\Throwable $error) {
            Storage::disk('local')->delete($path);
            throw $error;
        }

        return response()->json(['message' => 'Registration submitted. Your admin must approve your account before you can sign in.'], 201);
    }

    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);

        $user = User::where('email', strtolower(trim($data['email'])))->where('is_admin', true)->where('admin_enabled', true)->first();

        if (! $user || ! Hash::check($data['password'], $user->password)) {
            return response()->json(['message' => 'Invalid email or password.'], 401);
        }

        return response()->json([
            'token' => $user->createToken('admin dashboard', ['admin'], now()->addHours(8))->plainTextToken,
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
        ]);
    }

    public function adminProfile(Request $request): JsonResponse
    {
        return response()->json($request->user()->only(['id', 'name', 'email']));
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Signed out.']);
    }

    public function driverLogin(Request $request, DriverFleetController $fleet): JsonResponse
    {
        if (! in_array($request->header('X-Fare-Model'), ['schedules-v4', 'operations-v5'], true)) {
            return response()->json(['message' => 'Update Kilo Taxi to use the new fare settings.'], 426);
        }

        $data = $request->validate([
            'phone' => ['required', 'string', 'max:40', 'regex:/^[+0-9 ()-]+$/'],
            'password' => ['required', 'string', 'max:128'],
        ]);
        $driver = Driver::where('login_phone', Driver::normalizePhone($data['phone']))->first();

        if (! $driver || ! $driver->password || ! Hash::check($data['password'], $driver->password)) {
            return response()->json(['message' => 'Invalid phone number or password.'], 401);
        }
        if ($driver->registration_pending) {
            return response()->json(['message' => 'Your registration is awaiting admin approval.'], 403);
        }
        if ($driver->registration_rejected_at) {
            return response()->json(['message' => 'Your registration was rejected. Contact your admin for details.'], 403);
        }
        if (! $driver->enabled) {
            return response()->json(['message' => 'This driver account is disabled.'], 403);
        }

        $config = $fleet->driverConfig($driver, true, true, $request->header('X-Fare-Model') === 'operations-v5');

        return response()->json([
            'token' => $driver->createToken('mobile driver', ['driver'])->plainTextToken,
            ...$config,
        ]);
    }
}
