// Supabase Edge Function « lire-fiche » : lit la photo d'une fiche d'entretien
// manuscrite avec Mistral OCR et renvoie les champs pour pré-remplir le formulaire.
// - La clé Mistral est lue dans le secret MISTRAL_API_KEY (jamais dans l'application).
// - « Verify JWT » doit rester ACTIVÉ : seuls les utilisateurs connectés peuvent l'appeler.
// - Rien n'est enregistré ni journalisé : l'image et le résultat ne font que transiter.

const ORIGINES = ["https://romaindejss.github.io"];
const MODELE = "mistral-ocr-latest";
const TAILLE_MAX = 8 * 1024 * 1024; // ~8 Mo de base64

const SCHEMA = {
  type: "object",
  title: "FicheEntretien",
  additionalProperties: false,
  properties: {
    num: { type: "string", description: "Numéro de candidat (Parcoursup) écrit sur la fiche, chiffres uniquement. Vide si absent." },
    nom: { type: "string", description: "Nom de famille du candidat, tel qu'écrit. Vide si illisible." },
    prenom: { type: "string", description: "Prénom du candidat, tel qu'écrit. Vide si illisible." },
    note: { type: "string", description: "Note finale sur 20 attribuée par le jury, en nombre (ex. 12 ou 12.5). Vide si absente." },
    vigilance: { type: "boolean", description: "Vrai si le jury signale un point de vigilance, une réserve, une inquiétude ou un élément rédhibitoire." },
    motifVigilance: { type: "string", description: "Motif du point de vigilance, recopié mot pour mot. Vide sinon." },
    remarques: { type: "string", description: "Appréciation ou commentaire libre du jury, recopié mot pour mot. Mettre [illisible] pour un mot qu'on ne peut pas lire." },
    douteux: { type: "array", items: { type: "string" }, description: "Liste des champs (num, nom, prenom, note, motifVigilance, remarques) dont la lecture est incertaine." },
  },
  required: ["num", "nom", "prenom", "note", "vigilance", "motifVigilance", "remarques", "douteux"],
};

function cors(origine: string | null) {
  const ok = origine && ORIGINES.includes(origine) ? origine : ORIGINES[0];
  return {
    "Access-Control-Allow-Origin": ok,
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}

function rep(corps: unknown, statut: number, h: Record<string, string>) {
  return new Response(JSON.stringify(corps), { status: statut, headers: { ...h, "Content-Type": "application/json" } });
}

Deno.serve(async (req) => {
  const h = cors(req.headers.get("origin"));
  if (req.method === "OPTIONS") return new Response("ok", { headers: h });
  if (req.method !== "POST") return rep({ erreur: "méthode non autorisée" }, 405, h);

  const cle = Deno.env.get("MISTRAL_API_KEY");
  if (!cle) return rep({ erreur: "secret MISTRAL_API_KEY absent dans Supabase" }, 500, h);

  let image = "";
  try { image = String((await req.json()).image || ""); } catch { /* corps invalide */ }
  if (!/^data:image\/(jpeg|png|webp);base64,/.test(image)) return rep({ erreur: "image manquante ou format non pris en charge" }, 400, h);
  if (image.length > TAILLE_MAX) return rep({ erreur: "image trop lourde" }, 413, h);

  const r = await fetch("https://api.mistral.ai/v1/ocr", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Bearer " + cle },
    body: JSON.stringify({
      model: MODELE,
      document: { type: "image_url", image_url: image },
      document_annotation_format: {
        type: "json_schema",
        json_schema: { name: "document_annotation", strict: true, schema: SCHEMA },
      },
      include_image_base64: false,
    }),
  });

  if (!r.ok) {
    const t = (await r.text()).slice(0, 200);
    const msg = r.status === 401 ? "clé Mistral refusée" : r.status === 429 ? "quota Mistral atteint, réessayez dans une minute" : "Mistral a répondu " + r.status;
    console.error("lire-fiche: Mistral", r.status, t); // pas de contenu de fiche dans les journaux
    return rep({ erreur: msg }, 502, h);
  }

  const d = await r.json();
  let champs: Record<string, unknown> = {};
  try { champs = typeof d.document_annotation === "string" ? JSON.parse(d.document_annotation) : (d.document_annotation || {}); } catch { /* annotation illisible */ }
  const texte = (d.pages || []).map((p: { markdown?: string }) => p.markdown || "").join("\n\n");
  return rep({ champs, texte, modele: d.model || MODELE }, 200, h);
});
