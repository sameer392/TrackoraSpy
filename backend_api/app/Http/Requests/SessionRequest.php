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
            'device_id' => ['required', 'exists:family_devices,id'],
        ];
    }
}
