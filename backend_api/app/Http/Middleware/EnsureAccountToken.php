<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Lets only account (owner or requester) tokens through. Tokens issued to
 * a monitored device are refused here.
 */
class EnsureAccountToken
{
    public function handle(Request $request, Closure $next): Response
    {
        if (! $request->user() instanceof User) {
            return response()->json([
                'message' => 'This action needs a user account.',
            ], 403);
        }

        return $next($request);
    }
}
