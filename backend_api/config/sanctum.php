<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Default Stateful Domain
    |--------------------------------------------------------------------------
    |
    | These stateful domains allow cross-domain requests using your application's
    | session, similar to how Laravel handles "same-site" cookies. By default,
    | we'll consider the request to be stateful when it originates from your
    | domain or subdomain. You may override this with your own list.
    |
    */

    'stateful' => explode(',', env('SANCTUM_STATEFUL_DOMAINS', sprintf(
        '%s%s',
        'localhost,localhost:3000,127.0.0.1,127.0.0.1:8000,::1',
        env('APP_URL') ? ','.parse_url(env('APP_URL'), PHP_URL_HOST) : ''
    ))),

    /*
    |--------------------------------------------------------------------------
    | Sanctum Guards
    |--------------------------------------------------------------------------
    |
    | You may specify which guards Sanctum should utilize when generating the
    | authentication token for your API. If you are using stateful sessions
    | to verify requests, then this config isn't used at all.
    |
    */

    'guard' => [
        'api' => [
            'provider' => env('SANCTUM_GUARD_PROVIDER', null),
            'client' => env('SANCTUM_GUARD_CLIENT'),
            'web' =>  env('SANCTUM_WEB_CLIENTS', '*'),
            'requests' => ['api.user'],
        ],
    ],

    /*
    |--------------------------------------------------------------------------
    | Expiration Minutes
    |--------------------------------------------------------------------------
    |
    | You may specify the length of time (in minutes) a token should be valid
    | before becoming invalid. This can be useful for generating temporary
    | tokens which can only be used in a given amount of time.
    |
    */

    'expiration' => null,

    /*
    |--------------------------------------------------------------------------
    | Sanctum Middleware
    |--------------------------------------------------------------------------
    |
    | When utilizing the HTTP Verbs to generate API tokens for applications
    | other than your own, you may assign middleware to sanitize these requests
    | before they are authenticated. Here are two common examples of this.
    |
    */

    'middleware' => [
        'check:api.user',
    ],

];