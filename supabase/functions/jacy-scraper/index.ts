import { createClient } from "https://esm.sh/@supabase/supabase-js@2.38.4";
import * as cheerio from "https://esm.sh/cheerio@1.0.0-rc.12";

// Inicializa a sessão nativa de IA do Supabase (gera vetores de 384 dimensões sem bibliotecas externas)
const session = new Supabase.ai.Session('gte-small');

const FONTES_UFRJ = [
  {
    url: "https://devmobufrj.github.io/BandejApp/#/Cardapio",
    titulo: "Cardápio do Bandejão (Restaurante Universitário)",
    seletor_html: "div.item-page",
  },
  {
    url: "https://prefeitura.ufrj.br/servicos/transporte-integrado/linhas-internas/",
    titulo: "Horários dos Ônibus Internos (Intercampi)",
    seletor_html: "div.item-page",
  }
];

Deno.serve(async (req) => {
  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    );

    const resultados = [];

    for (const fonte of FONTES_UFRJ) {
      console.log(`Raspando: ${fonte.titulo}`);
      
      const resposta = await fetch(fonte.url);
      const html = await resposta.text();
      
      const $ = cheerio.load(html);
      const textoLimpo = $(fonte.seletor_html).text().replace(/\s+/g, ' ').trim();

      if (textoLimpo.length > 50) {
        // Gera o vetor nativamente no servidor do Supabase
        const embedding = await session.run(textoLimpo, {
          mean_pool: true,
          normalize: true,
        });

        const { error } = await supabase.from('jacy_conhecimento').upsert({
          url: fonte.url,
          titulo: fonte.titulo,
          conteudo: textoLimpo,
          embedding: Array.from(embedding)
        }, { onConflict: 'url' });

        if (error) throw error;
        resultados.push(`Atualizado: ${fonte.titulo}`);
      }
    }

    return new Response(JSON.stringify({ sucesso: true, atualizados: resultados }), {
      headers: { 'Content-Type': 'application/json' },
    });

  } catch (error) {
    console.error("Erro no Scraper:", error);
    return new Response(JSON.stringify({ erro: error.message }), { status: 500 });
  }
});