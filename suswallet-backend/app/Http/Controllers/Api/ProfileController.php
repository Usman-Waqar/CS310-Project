<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Profile\UpdateProfileRequest;
use App\Http\Resources\UserProfileResource;
use App\Services\ProfileService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProfileController extends Controller
{
    public function __construct(private readonly ProfileService $profileService) {}

    public function show(Request $request): JsonResponse
    {
        return response()->json([
            'data' => (new UserProfileResource($request->user()))->resolve($request),
        ]);
    }

    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $validated = $request->validated();
        $user = $this->profileService->update(
            user: $request->user(),
            attributes: $request->sanitizedAttributes(),
            avatarFile: $request->file('avatar'),
            hasAvatarPathInput: array_key_exists('avatar_path', $validated),
            avatarPathInput: $validated['avatar_path'] ?? null,
        );

        return response()->json([
            'message' => 'Profile updated successfully.',
            'data' => (new UserProfileResource($user))->resolve($request),
        ]);
    }
}
