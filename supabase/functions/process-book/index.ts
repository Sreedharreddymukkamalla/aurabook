import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.7";

interface ProcessBookRequest {
    storyId: string;  // ID of a pre-created story row
    pdfUrl: string;   // Public URL of the uploaded PDF
}

interface ChapterData {
    title: string;
    content: string;
    imagePrompt: string;
    musicMood: string;
}

interface GeminiBookResponse {
    title: string;
    chapters: ChapterData[];
}

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;

Deno.serve(async (req: Request) => {
    const { storyId, pdfUrl } = await req.json() as ProcessBookRequest;

    const supabase = createClient(
        Deno.env.get("SUPABASE_URL")!,
        Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    try {
        // ── Step 1: Extract book structure using Gemini ─────────────────────────
        console.log("Step 1: Extracting book structure with Gemini...");
        const bookData = await extractBookWithGemini(pdfUrl);

        // Update story title in DB
        await supabase.from("stories").update({ title: bookData.title }).eq("id", storyId);

        // ── Step 2: Process each chapter ────────────────────────────────────────
        for (let i = 0; i < bookData.chapters.length; i++) {
            const chapter = bookData.chapters[i];
            console.log(`Processing chapter ${i + 1}/${bookData.chapters.length}: "${chapter.title}"`);

            const [audioUrl, imageUrl, musicUrl] = await Promise.all([
                // Step 3: Generate narration with Gemini Native TTS
                generateAndUploadAudioWithGemini(supabase, storyId, i, chapter.content),
                // Step 4: Generate chapter poster with Gemini Native Imagen 3
                generateAndUploadPosterWithGemini(supabase, storyId, i, chapter.imagePrompt),
                // Step 5: Generate background music with Lyria
                generateAndUploadMusic(supabase, storyId, i, chapter.musicMood),
            ]);

            // Save chapter record
            await supabase.from("chapters").insert({
                story_id: storyId,
                title: chapter.title,
                content: chapter.content,
                order: i,
                audio_url: audioUrl,
                image_url: imageUrl,
                music_url: musicUrl,
            });
        }

        return new Response(JSON.stringify({ success: true, storyId }), {
            headers: { "Content-Type": "application/json" },
        });
    } catch (error) {
        console.error("Pipeline error:", error);
        return new Response(JSON.stringify({ error: (error as Error).message }), {
            status: 500,
            headers: { "Content-Type": "application/json" },
        });
    }
});

// ─── Gemini: PDF → Structured Book JSON ───────────────────────────────────────
async function extractBookWithGemini(pdfUrl: string): Promise<GeminiBookResponse> {
    const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${GEMINI_API_KEY}`,
        {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                contents: [{
                    parts: [
                        {
                            fileData: { mimeType: "application/pdf", fileUri: pdfUrl },
                        },
                        {
                            text: `Analyze this book/document and respond with ONLY valid JSON in this exact structure:
{
  "title": "Book Title",
  "chapters": [
    {
      "title": "Chapter Title",
      "content": "Full chapter text as a single string, suitable for text-to-speech narration",
      "imagePrompt": "A vivid, cinematic scene description for an AI image generator representing this chapter",
      "musicMood": "A short music description (genre, mood, tempo) suitable for background narration music, e.g. 'cinematic orchestral, slow and tense'"
    }
  ]
}
If there are no clear chapters, treat each major section as a chapter. Keep content faithful to the source text.`,
                        },
                    ],
                }],
                generationConfig: { responseMimeType: "application/json" },
            }),
        }
    );

    const data = await response.json();
    const text = data.candidates?.[0]?.content?.parts?.[0]?.text;
    if (!text) throw new Error("Gemini returned no content");
    return JSON.parse(text) as GeminiBookResponse;
}

// ─── Gemini Native TTS: Text → Audio ─────────────────────────────────────────
async function generateAndUploadAudioWithGemini(
    supabase: ReturnType<typeof createClient>,
    storyId: string,
    chapterIndex: number,
    text: string
): Promise<string> {
    // Use gemini-2.0-flash to generate native audio output
    const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${GEMINI_API_KEY}`,
        {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                contents: [{
                    parts: [{ text: `Please narrate the following text naturally and expressively: \n\n${text}` }]
                }],
                generationConfig: {
                    responseModalities: ["AUDIO"],
                    speechConfig: {
                        voiceConfig: {
                            prebuiltVoiceConfig: {
                                voiceName: "Aoede" // Aoede, Charon, Fenrir, Kore, Puck
                            }
                        }
                    }
                },
            }),
        }
    );

    if (!response.ok) throw new Error(`Gemini TTS error: ${await response.text()}`);
    const data = await response.json();
    const base64Audio = data.candidates?.[0]?.content?.parts?.[0]?.inlineData?.data;
    if (!base64Audio) throw new Error("No audio returned from Gemini");

    const audioBytes = Uint8Array.from(atob(base64Audio), (c) => c.charCodeAt(0));
    const path = `${storyId}/chapter_${chapterIndex}_narration.wav`;
    await supabase.storage.from("audio").upload(path, audioBytes, { contentType: "audio/wav", upsert: true });
    return supabase.storage.from("audio").getPublicUrl(path).data.publicUrl;
}

// ─── Gemini Native Imagen 3: Prompt → Image ──────────────────────────────────
async function generateAndUploadPosterWithGemini(
    supabase: ReturnType<typeof createClient>,
    storyId: string,
    chapterIndex: number,
    prompt: string
): Promise<string> {
    // Use Imagen 3 natively via the Gemini Developer API
    const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/imagen-3.0-generate-002:predict?key=${GEMINI_API_KEY}`,
        {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                instances: [{ prompt: `Cinematic audiobook chapter poster: ${prompt}` }],
                parameters: { sampleCount: 1, aspectRatio: "9:16" },
            }),
        }
    );

    if (!response.ok) throw new Error(`Gemini Imagen error: ${await response.text()}`);
    const data = await response.json();
    const base64Image = data.predictions?.[0]?.bytesBase64Encoded;
    if (!base64Image) throw new Error("No image returned from Gemini Imagen");

    const imageBytes = Uint8Array.from(atob(base64Image), (c) => c.charCodeAt(0));
    const path = `${storyId}/chapter_${chapterIndex}_poster.png`;
    await supabase.storage.from("images").upload(path, imageBytes, { contentType: "image/png", upsert: true });
    return supabase.storage.from("images").getPublicUrl(path).data.publicUrl;
}

// ─── Google Lyria: Mood → MP3 (placeholder — adapt when API is available) ────
async function generateAndUploadMusic(
    supabase: ReturnType<typeof createClient>,
    storyId: string,
    chapterIndex: number,
    musicMood: string
): Promise<string> {
    console.log(`[Lyria] Music mood: "${musicMood}" (placeholder — not yet generated)`);
    const path = `${storyId}/chapter_${chapterIndex}_music.mp3`;
    const emptyBuffer = new Uint8Array(0);
    await supabase.storage.from("music").upload(path, emptyBuffer, { contentType: "audio/mpeg", upsert: true });
    return supabase.storage.from("music").getPublicUrl(path).data.publicUrl;
}
