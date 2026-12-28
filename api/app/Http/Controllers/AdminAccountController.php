<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class AdminAccountController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(User::where('is_admin', true)
            ->orderBy('name')->get(['id', 'name', 'email', 'admin_enabled', 'created_at']));
    }

    public function store(Request $request): JsonResponse
    {
        $data = $this->validateAccount($request);

        $admin = DB::transaction(function () use ($request, $data) {
            $this->lockAdmins($request->user()->id);
            $admin = new User();
            $admin->forceFill([
                'name' => $data['name'], 'email' => $data['email'],
                'password' => Hash::make($data['password']),
                'is_admin' => true, 'admin_enabled' => true,
            ])->save();

            return $admin;
        });

        return response()->json($admin->only(['id', 'name', 'email', 'admin_enabled', 'created_at']), 201);
    }

    public function update(Request $request, User $admin): JsonResponse
    {
        abort_unless($admin->is_admin, 404);
        $data = $this->validateAccount($request, $admin);

        DB::transaction(function () use ($request, $admin, $data) {
            $this->lockAdmins($request->user()->id);
            $admin->refresh();
            abort_unless($admin->is_admin, 404);
            if ($admin->id === $request->user()->id && array_key_exists('admin_enabled', $data) && ! $data['admin_enabled']) {
                throw ValidationException::withMessages(['admin_enabled' => 'You cannot disable your own account.']);
            }
            $changes = $data;
            if (isset($changes['password'])) {
                $changes['password'] = Hash::make($changes['password']);
            }
            $revoke = isset($changes['password'])
                || (isset($changes['email']) && $changes['email'] !== $admin->email)
                || (isset($changes['admin_enabled']) && ! $changes['admin_enabled']);
            $admin->forceFill($changes)->save();
            if ($revoke) {
                $admin->tokens()->delete();
            }
        });

        return response()->json($admin->fresh()->only(['id', 'name', 'email', 'admin_enabled', 'created_at']));
    }

    public function destroy(Request $request, User $admin): JsonResponse
    {
        abort_unless($admin->is_admin, 404);
        DB::transaction(function () use ($request, $admin) {
            $this->lockAdmins($request->user()->id);
            abort_if($admin->id === $request->user()->id, 422, 'You cannot delete your own account.');
            $admin->tokens()->delete();
            $admin->delete();
        });

        return response()->json(['message' => 'Admin account deleted.']);
    }

    private function lockAdmins(int $actorId): void
    {
        $active = User::where('is_admin', true)->where('admin_enabled', true)
            ->orderBy('id')->lockForUpdate()->pluck('id');
        abort_unless($active->contains($actorId), 403);
    }

    private function validateAccount(Request $request, ?User $admin = null): array
    {
        if (is_string($request->input('email'))) {
            $request->merge(['email' => strtolower(trim((string) $request->input('email')))]);
        }
        $required = $admin ? ['sometimes', 'required'] : ['required'];

        return $request->validate([
            'name' => [...$required, 'string', 'max:255'],
            'email' => [...$required, 'email', 'max:255', Rule::unique('users', 'email')->ignore($admin?->id)],
            'password' => [...$required, 'string', 'min:10', 'max:128', 'confirmed'],
            ...($admin ? ['admin_enabled' => ['sometimes', 'boolean']] : []),
        ]);
    }
}
