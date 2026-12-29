<?php

use Illuminate\Support\Facades\Route;

Route::redirect('/', '/admin');

Route::get('/admin', function () {
    $dashboard = public_path('dashboard/index.html');

    abort_unless(is_file($dashboard), 503, 'The dashboard has not been built.');

    return response()->file($dashboard, [
        'Cache-Control' => 'no-cache, private',
        'Content-Security-Policy' => "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://tile.openstreetmap.org; font-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'",
        'X-Content-Type-Options' => 'nosniff',
        'X-Frame-Options' => 'DENY',
        'Referrer-Policy' => 'strict-origin-when-cross-origin',
    ])->setPrivate();
})->name('admin.dashboard');
