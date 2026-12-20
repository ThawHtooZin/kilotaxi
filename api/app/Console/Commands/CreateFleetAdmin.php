<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;

class CreateFleetAdmin extends Command
{
    protected $signature = 'fleet:admin {email?} {--name=}';

    protected $description = 'Create a fleet dashboard administrator';

    public function handle(): int
    {
        $email = $this->argument('email') ?: $this->ask('Administrator email');
        $name = $this->option('name') ?: $this->ask('Administrator name');

        if (! filter_var($email, FILTER_VALIDATE_EMAIL) || ! is_string($name) || trim($name) === '') {
            $this->error('A valid email and name are required.');

            return self::FAILURE;
        }

        if (User::where('email', $email)->exists()) {
            $this->error('An administrator with this email already exists.');

            return self::FAILURE;
        }

        $password = $this->secret('Password (at least 12 characters)');
        $confirmation = $this->secret('Confirm password');

        if (! is_string($password) || strlen($password) < 12 || $password !== $confirmation) {
            $this->error('Passwords must match and contain at least 12 characters.');

            return self::FAILURE;
        }

        User::forceCreate([
            'name' => trim($name),
            'email' => strtolower($email),
            'password' => $password,
            'is_admin' => true,
        ]);
        $this->info('Administrator created.');

        return self::SUCCESS;
    }
}
