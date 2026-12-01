<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class FcmService
{
    public function sendToUser(?User $user, string $title, string $body): array
    {
        if (! $user) {
            return [
                'success' => false,
                'message' => 'User pemilik foto tidak ditemukan.',
            ];
        }

        if (empty($user->fcm_token)) {
            return [
                'success' => false,
                'message' => "User {$user->name} ({$user->email}) belum memiliki FCM token.",
            ];
        }

        try {
            $jsonRaw = $this->getCredentialsJson();
            if (! $jsonRaw) {
                return [
                    'success' => false,
                    'message' => 'Kredensial Firebase tidak ditemukan di server.',
                ];
            }

            $credentials = json_decode($jsonRaw, true);
            $projectId = $credentials['project_id'] ?? null;
            $accessToken = $this->getGoogleAccessToken($credentials);

            if (! $accessToken || ! $projectId) {
                return [
                    'success' => false,
                    'message' => 'Gagal membuat Google Access Token untuk FCM.',
                ];
            }

            $payload = [
                'message' => [
                    'token' => $user->fcm_token,
                    'notification' => [
                        'title' => $title,
                        'body' => $body,
                    ],
                    'android' => [
                        'priority' => 'HIGH',
                        'notification' => [
                            'channel_id' => 'her_space_channel_v7',
                            'sound' => 'herspace',
                            'default_sound' => false,
                            'notification_priority' => 'PRIORITY_MAX',
                        ],
                    ],
                    'apns' => [
                        'payload' => [
                            'aps' => [
                                'sound' => 'herspace.wav',
                            ],
                        ],
                    ],
                ],
            ];

            $response = Http::withToken($accessToken)
                ->post("https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send", $payload);

            if ($response->successful()) {
                $tokenTail = substr($user->fcm_token, -6);

                return [
                    'success' => true,
                    'message' => "Terkirim ke {$user->name} ({$user->email}) • token ...{$tokenTail}",
                ];
            }

            Log::error('FCM Push Failed: ' . $response->body());

            return [
                'success' => false,
                'message' => 'Firebase menolak pengiriman: ' . ($response->json('error.message') ?? 'Token tidak valid.'),
            ];
        } catch (\Throwable $e) {
            Log::error('FCM Push Error: ' . $e->getMessage());

            return [
                'success' => false,
                'message' => 'Terjadi kesalahan server saat mengirim notifikasi.',
            ];
        }
    }

    private function base64UrlEncode(string $data): string
    {
        return str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($data));
    }

    private function getCredentialsJson(): ?string
    {
        if (env('FIREBASE_CREDENTIALS_BASE64')) {
            return base64_decode(env('FIREBASE_CREDENTIALS_BASE64'));
        }

        $credentialsPath = storage_path('app/firebase/firebase-credentials.json');
        if (file_exists($credentialsPath)) {
            return file_get_contents($credentialsPath);
        }

        return null;
    }

    private function getGoogleAccessToken(array $credentials): ?string
    {
        $clientEmail = $credentials['client_email'] ?? null;
        $privateKey = $credentials['private_key'] ?? null;

        if (! $clientEmail || ! $privateKey) {
            return null;
        }

        $now = time();
        $header = $this->base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $payload = $this->base64UrlEncode(json_encode([
            'iss' => $clientEmail,
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud' => 'https://oauth2.googleapis.com/token',
            'exp' => $now + 3600,
            'iat' => $now,
        ]));

        $signatureInput = "{$header}.{$payload}";
        openssl_sign($signatureInput, $signature, $privateKey, 'SHA256');
        $jwt = "{$signatureInput}." . $this->base64UrlEncode($signature);

        $response = Http::asForm()->post('https://oauth2.googleapis.com/token', [
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $jwt,
        ]);

        return $response->json('access_token');
    }
}