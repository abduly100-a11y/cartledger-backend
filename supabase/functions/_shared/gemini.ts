// =============================================================================
// CARTLEDGER — EDGE FUNCTIONS SHARED: GEMINI CLIENT
// =============================================================================

export interface GeminiContentPart {
  text?: string;
  inlineData?: {
    mimeType: string;
    data: string; // base64
  };
}

export interface GeminiContent {
  role?: "user" | "model" | "system";
  parts: GeminiContentPart[];
}

export class GeminiService {
  private apiKey: string | null;
  private model: string;

  constructor() {
    this.apiKey = Deno.env.get("GEMINI_API_KEY") || null;
    this.model = Deno.env.get("GEMINI_MODEL") || "gemini-2.0-flash";
  }

  public isConfigured(): boolean {
    return !!this.apiKey;
  }

  public async generateStructured<T>(
    contents: GeminiContent[],
    systemInstruction: string,
    jsonSchema: unknown,
    validateFn: (data: unknown) => { success: true; data: T } | { success: false; error: unknown },
    timeoutMs = 55000
  ): Promise<T> {
    if (!this.apiKey) {
      throw new GeminiConfigError("GEMINI_API_KEY is not configured in Supabase secrets");
    }

    const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${this.model}:generateContent?key=${this.apiKey}`;

    const requestBody = {
      contents,
      systemInstruction: {
        parts: [{ text: systemInstruction }],
      },
      generationConfig: {
        responseMimeType: "application/json",
        responseSchema: jsonSchema,
        temperature: 0.1,
      },
    };

    let attempts = 0;
    while (attempts < 2) {
      attempts++;
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);

      try {
        const response = await fetch(endpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
          },
          body: JSON.stringify(requestBody),
          signal: controller.signal,
        });

        clearTimeout(timer);

        if (!response.ok) {
          const errText = await response.text();
          console.error(`Gemini API error (Status ${response.status})`);
          throw new Error(`Gemini API error: ${response.status}`);
        }

        const data = await response.json();
        const candidateText = data.candidates?.[0]?.content?.parts?.[0]?.text;

        if (!candidateText) {
          throw new Error("Gemini returned an empty candidate");
        }

        const parsedJson = JSON.parse(candidateText);
        const validation = validateFn(parsedJson);

        if (validation.success) {
          return validation.data;
        } else {
          console.warn(`Gemini structured response schema mismatch (attempt ${attempts}/2)`);
          if (attempts >= 2) {
            throw new Error("Failed schema validation after retry");
          }
        }
      } catch (err: unknown) {
        clearTimeout(timer);
        if (attempts >= 2) {
          throw err;
        }
      }
    }

    throw new Error("Gemini generation failed");
  }

  public async generateText(
    contents: GeminiContent[],
    systemInstruction: string,
    timeoutMs = 25000
  ): Promise<string> {
    if (!this.apiKey) {
      throw new GeminiConfigError("GEMINI_API_KEY is not configured in Supabase secrets");
    }

    const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${this.model}:generateContent?key=${this.apiKey}`;

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);

    try {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents,
          systemInstruction: { parts: [{ text: systemInstruction }] },
          generationConfig: { temperature: 0.2 },
        }),
        signal: controller.signal,
      });

      clearTimeout(timer);

      if (!response.ok) {
        console.error(`Gemini text API error (Status ${response.status})`);
        throw new Error(`Gemini API error: ${response.status}`);
      }

      const data = await response.json();
      const candidateText = data.candidates?.[0]?.content?.parts?.[0]?.text;
      return candidateText || "I could not find an answer based on your confirmed purchases.";
    } finally {
      clearTimeout(timer);
    }
  }
}

export class GeminiConfigError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "GeminiConfigError";
  }
}
