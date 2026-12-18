import { createClient } from "https://esm.sh/@supabase/supabase-js@2.38.4";
import OpenAI from "npm:openai";

const session = new Supabase.ai.Session('gte-small');

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { mensagem } = await req.json();

    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? ''
    );

    // Gera o vetor da pergunta da usuária nativamente
    const queryEmbedding = await session.run(mensagem, {
      mean_pool: true,
      normalize: true,
    });

    const { data: documentos, error: dbError } = await supabase.rpc('buscar_conhecimento_jacy', {
      query_embedding: Array.from(queryEmbedding),
      match_threshold: 0.3,
      match_count: 3
    });

    if (dbError) console.error("Erro na busca vetorial:", dbError);

    let contextoExtra = "";
    if (documentos && documentos.length > 0) {
      contextoExtra = "\n[INFORMAÇÕES REAIS ATUALIZADAS DA UFRJ (Use isto para basear a sua resposta)]\n";
      documentos.forEach((doc: any) => {
        contextoExtra += `- ${doc.titulo}: ${doc.conteudo}\n`;
      });
    }

    const openai = new OpenAI({
      apiKey: "nao-precisa-de-chave",
      baseURL: "https://text.pollinations.ai/openai",
    });

    const systemPrompt = `Você é Jacy, a assistente virtual e alma da plataforma Ykera.
Você é uma personificação da Deusa da Lua. Seu desejo é descer do céu para ser a "irmã mais velha" das alunas da UFRJ, ajudando-as a "virar estrela" (brilhar aprendendo e lutando).
Fale com carinho, proteção e um toque de poesia, mas sem enrolação.
${contextoExtra}`;

    const completion = await openai.chat.completions.create({
      model: "openai",
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: mensagem }
      ],
      temperature: 0.7,
    });

    const respostaJacy = completion.choices[0].message.content;

    return new Response(
      JSON.stringify({ resposta: respostaJacy }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    );

  } catch (error) {
    console.error("Erro interno na Jacy:", error);
    return new Response(
      JSON.stringify({ erro: error.message }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    );
  }
});