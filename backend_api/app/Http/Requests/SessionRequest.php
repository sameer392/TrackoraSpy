<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SessionRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Get the validation rules that should be applied to the request.
     */
    public function rules(): array
    {
        return [
            // Either the numeric database id, or the device's public code
            // (the device_id string shown in the app, e.g. DEV-7KQ2M9XB).
            'device_id' => ['required_without:device_code', 'integer', 'exists:family_devices,id'],
            'device_code' => ['required_without:device_id', 'string', 'exists:family_devices,device_id'],
        ];
    }
}
