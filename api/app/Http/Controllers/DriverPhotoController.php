<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class DriverPhotoController extends Controller
{
    public static function rules(): array
    {
        return ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120', 'dimensions:max_width=6000,max_height=6000'];
    }

    public static function store(UploadedFile $photo): string
    {
        $path = $photo->store('driver-photos', 'local');
        abort_unless($path, 500, 'Could not save the profile photo. Check server storage permissions.');

        return $path;
    }

    public function update(Request $request, Driver $driver): JsonResponse
    {
        $request->validate(['profile_photo' => self::rules()]);
        $path = self::store($request->file('profile_photo'));
        $old = $driver->profile_photo_path;
        try {
            $driver->update(['profile_photo_path' => $path]);
        } catch (\Throwable $error) {
            Storage::disk('local')->delete($path);
            throw $error;
        }
        if ($old) {
            Storage::disk('local')->delete($old);
        }

        return response()->json($driver->fresh());
    }

    public function own(Request $request): StreamedResponse
    {
        return $this->respond($request->user());
    }

    public function admin(Driver $driver): StreamedResponse
    {
        return $this->respond($driver);
    }

    private function respond(Driver $driver): StreamedResponse
    {
        $disk = Storage::disk('local');
        $path = $driver->profile_photo_path;
        abort_unless($path && $disk->exists($path), 404);

        return $disk->response($path, null, [
            'Content-Type' => $disk->mimeType($path) ?: 'application/octet-stream',
            'Cache-Control' => 'private, no-store',
            'X-Content-Type-Options' => 'nosniff',
        ], 'inline');
    }
}
