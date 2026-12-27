<?php

namespace App\Http\Controllers\API;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Carbon\Carbon;

/**
 * Contrôleur universel ConsultIA / Bonkano Copilot
 * Emplacement serveur : /var/www/kivilaravel/app/Http/Controllers/API/DoctorCopilotController.php
 */
class DoctorCopilotController extends Controller
{
    /**
     * Supprime tous les marqueurs Markdown (**gras**, ### titres, * puces)
     * pour garantir un compte-rendu médical en texte brut naturel.
     */
    private function cleanMarkdown(string $text): string
    {
        $lines = preg_split('/\r\n|\r|\n/', $text);
        $cleaned = [];

        foreach ($lines as $line) {
            $trimmed = rtrim($line);
            if (preg_match('/^\s*([-*_]){3,}\s*$/', $trimmed)) {
                continue;
            }
            $trimmed = preg_replace('/^\s*#{1,6}\s*/', '', $trimmed);
            $trimmed = preg_replace('/^(\s*)\*\s+/', '$1- ', $trimmed);
            $trimmed = str_replace(['**', '__', '`'], '', $trimmed);
            $cleaned[] = $trimmed;
        }

        $result = implode("\n", $cleaned);
        return trim(preg_replace('/\n{3,}/', "\n\n", $result));
    }

    public function generateReport(Request $request)
    {
        try {
            if (!$request->hasFile('audio_file')) {
                return response()->json([
                    'status' => false,
                    'message' => 'Aucun fichier audio fourni (audio_file manquant).'
                ], 400);
            }

            $audioFile = $request->file('audio_file');
            $mimeType = $audioFile->getMimeType() ?: 'audio/mp4';
            $audioBase64 = base64_encode(file_get_contents($audioFile->getRealPath()));

            $specialty = trim($request->input('specialty', 'Neurologie et Santé Mentale'));
            $specialtyHint = trim($request->input('specialty_hint', ''));
            $reportType = trim($request->input('report_type', 'consultation_standard'));
            $reportTypeLabel = trim($request->input('report_type_label', 'Compte-rendu de consultation'));
            $structurePrompt = trim($request->input('structure_prompt', ''));
            $patientName = trim($request->input('patient_name', ''));
            $clinicalNotes = trim($request->input('clinical_notes', ''));

            if ($structurePrompt === '') {
                $structurePrompt = <<<EOT
Format attendu (texte médical brut, SANS astérisques ** ni dièses #) :
MOTIF DE CONSULTATION :
ANTÉCÉDENTS ET CONTEXTE :
HISTOIRE DE LA MALADIE :
EXAMEN CLINIQUE :
CONCLUSION :
CONDUITE À TENIR :
EOT;
            }

            $patientContext = $patientName !== '' ? "Patient : {$patientName}\n" : '';
            $notesContext = $clinicalNotes !== '' ? "Notes cliniques / Constantes : {$clinicalNotes}\n" : '';
            $hintContext = $specialtyHint !== '' ? "Spécificités ({$specialty}) : {$specialtyHint}\n" : '';

            $systemPrompt = <<<PROMPT
Tu es un médecin expérimenté spécialisé en {$specialty} qui rédige son propre document médical : "{$reportTypeLabel}" à partir de l'écoute de la consultation.

{$patientContext}{$notesContext}{$hintContext}

{$structurePrompt}

Consignes strictes de style et de formatage :
- INTERDICTION ABSOLUE d'utiliser du formatage Markdown : n'utilise jamais d'astérisques (**), jamais de dièses (# ou ###), jamais de listes avec *. Écris en texte brut propre comme dans un logiciel médical professionnel (Weda, Doctolib, Crossway).
- Écris les titres des rubriques en MAJUSCULES suivis de deux-points (exemple : MOTIF DE CONSULTATION :).
- Adopte un vrai style médical français sobre, direct et concis (style d'observation clinique rédigée par un praticien humain, sans phrases scolaires ni formules artificielles d'IA).
- Ne jamais inventer de constantes vitales, signes physiques ou posologies non mentionnés. Si un élément n'a pas été abordé, ne l'invente pas.
PROMPT;

            $geminiApiKey = env('GEMINI_API_KEY') ?: config('services.gemini.key');
            if (!$geminiApiKey) {
                return response()->json([
                    'status' => false,
                    'message' => 'Clé API IA (GEMINI_API_KEY) non configurée sur le serveur.'
                ], 500);
            }

            $model = env('GEMINI_MODEL', 'gemini-2.0-flash');
            $endpoint = "https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent?key={$geminiApiKey}";

            $payload = [
                'contents' => [
                    [
                        'parts' => [
                            ['text' => $systemPrompt],
                            [
                                'inline_data' => [
                                    'mime_type' => $mimeType,
                                    'data' => $audioBase64,
                                ]
                            ]
                        ]
                    ]
                ],
                'generationConfig' => [
                    'temperature' => 0.15,
                    'maxOutputTokens' => 4096,
                ]
            ];

            $response = Http::timeout(180)->post($endpoint, $payload);

            if (!$response->successful()) {
                Log::error('ConsultIA Gemini API Error', [
                    'status' => $response->status(),
                    'body' => $response->body()
                ]);
                return response()->json([
                    'status' => false,
                    'message' => 'Erreur lors de l\'analyse (' . $response->status() . ').'
                ], 500);
            }

            $json = $response->json();
            $rawReportText = $json['candidates'][0]['content']['parts'][0]['text'] ?? null;

            if (!$rawReportText) {
                return response()->json([
                    'status' => false,
                    'message' => 'Impossible d\'extraire le compte-rendu de cet enregistrement.'
                ], 422);
            }

            $reportText = $this->cleanMarkdown($rawReportText);

            $userId = Auth::id() ?: $request->input('doctor_id');
            $title = $patientName !== ''
                ? "{$reportTypeLabel} - {$patientName}"
                : "{$reportTypeLabel} ({$specialty})";

            $reportId = null;
            try {
                if (DB::getSchemaBuilder()->hasTable('copilot_reports')) {
                    $reportId = DB::table('copilot_reports')->insertGetId([
                        'doctor_id' => $userId,
                        'title' => $title,
                        'specialty' => $specialty,
                        'patient_name' => $patientName ?: null,
                        'report_text' => $reportText,
                        'created_at' => Carbon::now(),
                        'updated_at' => Carbon::now(),
                    ]);
                }
            } catch (\Throwable $dbErr) {
                Log::warning('ConsultIA DB save warning: ' . $dbErr->getMessage());
            }

            return response()->json([
                'status' => true,
                'report_id' => $reportId,
                'title' => $title,
                'specialty' => $specialty,
                'report_type' => $reportType,
                'report_text' => $reportText,
                'formatted_date' => Carbon::now()->format('d/m/Y H:i'),
            ]);
        } catch (\Throwable $e) {
            Log::error('ConsultIA Exception: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Erreur serveur : ' . $e->getMessage(),
            ], 500);
        }
    }

    public function getReports(Request $request)
    {
        try {
            $userId = Auth::id() ?: $request->query('doctor_id');
            if (!DB::getSchemaBuilder()->hasTable('copilot_reports')) {
                return response()->json(['status' => true, 'data' => []]);
            }

            $query = DB::table('copilot_reports')->orderByDesc('id');
            if ($userId) {
                $query->where('doctor_id', $userId);
            }

            $rows = $query->limit(100)->get()->map(function ($row) {
                return [
                    'id' => $row->id,
                    'doctor_id' => $row->doctor_id,
                    'title' => $this->cleanMarkdown($row->title ?? 'Compte-rendu'),
                    'specialty' => $row->specialty ?? 'Médecine Générale',
                    'report_text' => $this->cleanMarkdown($row->report_text ?? ''),
                    'patient_name' => $row->patient_name ?? null,
                    'formatted_date' => $row->created_at
                        ? Carbon::parse($row->created_at)->format('d/m/Y H:i')
                        : '',
                ];
            });

            return response()->json([
                'status' => true,
                'data' => $rows,
            ]);
        } catch (\Throwable $e) {
            return response()->json([
                'status' => false,
                'message' => $e->getMessage(),
            ], 500);
        }
    }

    public function deleteReport($id)
    {
        try {
            $userId = Auth::id();
            $query = DB::table('copilot_reports')->where('id', $id);
            if ($userId) {
                $query->where('doctor_id', $userId);
            }
            $query->delete();

            return response()->json([
                'status' => true,
                'message' => 'Compte-rendu supprimé avec succès.',
            ]);
        } catch (\Throwable $e) {
            return response()->json([
                'status' => false,
                'message' => $e->getMessage(),
            ], 500);
        }
    }
}
