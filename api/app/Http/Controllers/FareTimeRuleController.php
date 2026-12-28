<?php

namespace App\Http\Controllers;

use App\Models\FareTimeRule;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class FareTimeRuleController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(FareTimeRule::orderBy('start_minute')->get());
    }

    public function store(Request $request): JsonResponse
    {
        return response()->json(FareTimeRule::create($this->validateRule($request)), 201);
    }

    public function update(Request $request, FareTimeRule $rule): JsonResponse
    {
        $rule->update($this->validateRule($request));

        return response()->json($rule->fresh());
    }

    public function destroy(FareTimeRule $rule): JsonResponse
    {
        $rule->delete();

        return response()->json(['message' => 'Time rule deleted.']);
    }

    private function validateRule(Request $request): array
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:100'],
            'start_minute' => ['required', 'integer', 'between:0,1439'],
            'end_minute' => ['required', 'integer', 'between:0,1439', 'different:start_minute'],
            'amount' => ['required', 'integer', 'min:1', 'max:10000000'],
            'enabled' => ['required', 'boolean'],
        ]);

        return $data;
    }
}
