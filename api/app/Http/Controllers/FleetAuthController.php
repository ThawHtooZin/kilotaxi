<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class FleetAuthController extends Controller
{
    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);

        $user = User::where('email', strtolower(trim($data['email'])))->where('is_admin', true)->first();

        if (! $user || ! Hash::check($data['password'], $user->password)) {
            return response()->json(['message' => 'Invalid email or password.'], 401);
        }

        return response()->json([
            'token' => $user->createToken('admin dashboard', ['admin'], now()->addHours(8))->plainTextToken,
            'name' => $user->name,
            'email' => $user->email,
        ]);
    }

    public function adminProfile(Request $request): JsonResponse
    {
        return response()->json($request->user()->only(['name', 'email']));
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Signed out.']);
    }

    public function driverLogin(Request $request, DriverFleetController $fleet): JsonResponse
    {
        if (! in_array($request->header('X-Fare-Model'), ['blocks-v1', 'areas-v1'], true)) {
            return response()->json(['message' => 'Update Kilo Taxi to use the new fare settings.'], 426);
        }

        $data = $request->validate([
            'phone' => ['required', 'string', 'max:40', 'regex:/^[+0-9 ()-]+$/'],
            'password' => ['required', 'string', 'max:128'],
        ]);
        $driver = Driver::where('login_phone', Driver::normalizePhone($data['phone']))->first();

        if (! $driver || ! $driver->enabled || ! $driver->password || ! Hash::check($data['password'], $driver->password)) {
            return response()->json(['message' => 'Invalid phone number or password.'], 401);
        }

        $config = $fleet->driverConfig($driver, $request->header('X-Fare-Model') === 'areas-v1');

        return response()->json([
            'token' => $driver->createToken('mobile driver', ['driver'])->plainTextToken,
            ...$config,
        ]);
    }
}
