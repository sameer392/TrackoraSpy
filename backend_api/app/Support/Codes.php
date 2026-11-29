<?php

namespace App\Support;

use Illuminate\Support\Str;

/**
 * Human-friendly codes built from an alphabet without look-alike characters
 * (no 0/O or 1/I).
 */
class Codes
{
    private const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    /** Returns a random code of [length] characters, e.g. 7KQ2M9XB. */
    public static function random(int $length = 8): string
    {
        $alphabet = self::ALPHABET;
        $max = strlen($alphabet) - 1;
        $code = '';
        for ($i = 0; $i < $length; $i++) {
            $code .= $alphabet[random_int(0, $max)];
        }

        return $code;
    }

    /** Uppercases and strips separators, so "ab2k-9xq4" matches "AB2K9XQ4". */
    public static function normalize(string $input): string
    {
        return strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $input) ?? '');
    }

    /** Formats an 8-character code as XXXX-XXXX for display. */
    public static function display(string $code): string
    {
        return substr($code, 0, 4).'-'.substr($code, 4);
    }

    public static function hash(string $normalized): string
    {
        return hash('sha256', $normalized);
    }
}
