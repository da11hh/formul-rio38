-- =====================================================
-- MIGRAÇÃO: Sistema de Qualificação de Leads Integrado
-- Data: 24 de outubro de 2025
-- Versão: 3.0.0
-- =====================================================

-- =====================================================
-- 1. TABELA: leads (Central do Sistema)
-- =====================================================

CREATE TABLE IF NOT EXISTS leads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Identificação
  telefone VARCHAR(20) NOT NULL,
  telefone_normalizado VARCHAR(20) UNIQUE NOT NULL,
  nome VARCHAR(255),
  email VARCHAR(255),
  
  -- Origem do lead
  origem VARCHAR(50) DEFAULT 'whatsapp' CHECK (origem IN ('whatsapp', 'formulario', 'manual', 'indicacao', 'website')),
  
  -- Status do formulário (Funil)
  formulario_enviado BOOLEAN DEFAULT FALSE,
  formulario_enviado_em TIMESTAMPTZ,
  formulario_iniciado BOOLEAN DEFAULT FALSE,
  formulario_iniciado_em TIMESTAMPTZ,
  formulario_concluido BOOLEAN DEFAULT FALSE,
  formulario_concluido_em TIMESTAMPTZ,
  
  -- Link e Formulário
  formulario_link_id UUID,
  formulario_id UUID REFERENCES forms(id) ON DELETE SET NULL,
  
  -- Qualificação
  pontuacao INTEGER CHECK (pontuacao >= 0 AND pontuacao <= 100),
  status_qualificacao VARCHAR(20) DEFAULT 'pendente' CHECK (status_qualificacao IN ('aprovado', 'reprovado', 'pendente', 'em_analise', 'desqualificado')),
  nivel_qualificacao VARCHAR(20) CHECK (nivel_qualificacao IN ('hot', 'warm', 'cold', 'unqualified')),
  motivo_reprovacao TEXT,
  
  -- Dados do WhatsApp
  whatsapp_id VARCHAR(100),
  whatsapp_instance VARCHAR(100),
  primeira_mensagem_em TIMESTAMPTZ,
  ultima_mensagem_em TIMESTAMPTZ,
  ultima_interacao_em TIMESTAMPTZ,
  total_mensagens INTEGER DEFAULT 0,
  
  -- Engagement
  tempo_resposta_segundos INTEGER,
  tempo_preenchimento_segundos INTEGER,
  tentativas_preenchimento INTEGER DEFAULT 0,
  
  -- Metadados
  tags TEXT[],
  observacoes TEXT,
  responsavel_id UUID,
  prioridade VARCHAR(20) DEFAULT 'normal' CHECK (prioridade IN ('alta', 'normal', 'baixa')),
  
  -- Tracking
  dispositivo VARCHAR(50),
  navegador VARCHAR(50),
  ip_address VARCHAR(45),
  
  -- Timestamps
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

-- Índices para performance
CREATE INDEX IF NOT EXISTS idx_leads_telefone_norm ON leads(telefone_normalizado);
CREATE INDEX IF NOT EXISTS idx_leads_status_qualif ON leads(status_qualificacao);
CREATE INDEX IF NOT EXISTS idx_leads_nivel_qualif ON leads(nivel_qualificacao);
CREATE INDEX IF NOT EXISTS idx_leads_whatsapp_id ON leads(whatsapp_id);
CREATE INDEX IF NOT EXISTS idx_leads_formulario_id ON leads(formulario_id);
CREATE INDEX IF NOT EXISTS idx_leads_created_at ON leads(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_leads_ultima_interacao ON leads(ultima_interacao_em DESC);

-- =====================================================
-- 2. TABELA: lead_historico (Auditoria)
-- =====================================================

CREATE TABLE IF NOT EXISTS lead_historico (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lead_id UUID NOT NULL REFERENCES leads(id) ON DELETE CASCADE,
  
  tipo_evento VARCHAR(50) NOT NULL,
  descricao TEXT,
  dados JSONB,
  
  usuario_id UUID,
  usuario_nome VARCHAR(255),
  
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_historico_lead_id ON lead_historico(lead_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_historico_tipo ON lead_historico(tipo_evento);

-- =====================================================
-- 3. TABELA: formulario_links (Links Únicos)
-- =====================================================

CREATE TABLE IF NOT EXISTS formulario_links (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  form_id UUID NOT NULL REFERENCES forms(id) ON DELETE CASCADE,
  lead_id UUID REFERENCES leads(id) ON DELETE CASCADE,
  
  token VARCHAR(100) UNIQUE NOT NULL,
  
  acessos INTEGER DEFAULT 0,
  primeiro_acesso_em TIMESTAMPTZ,
  ultimo_acesso_em TIMESTAMPTZ,
  
  ativo BOOLEAN DEFAULT TRUE,
  expiracao_em TIMESTAMPTZ,
  
  criado_por VARCHAR(255),
  observacoes TEXT,
  
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_formulario_links_token ON formulario_links(token);
CREATE INDEX IF NOT EXISTS idx_formulario_links_lead ON formulario_links(lead_id);
CREATE INDEX IF NOT EXISTS idx_formulario_links_form ON formulario_links(form_id);

-- =====================================================
-- 4. ATUALIZAR TABELA: form_submissions
-- =====================================================

-- Adicionar coluna lead_id se não existir
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'lead_id'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN lead_id UUID REFERENCES leads(id) ON DELETE SET NULL;
  END IF;
END $$;

-- Adicionar colunas de tracking se não existirem
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'pontuacao_detalhes'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN pontuacao_detalhes JSONB;
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'tempo_preenchimento_segundos'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN tempo_preenchimento_segundos INTEGER;
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'ip_address'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN ip_address VARCHAR(45);
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'user_agent'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN user_agent TEXT;
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'dispositivo'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN dispositivo VARCHAR(50);
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'form_submissions' AND column_name = 'navegador'
  ) THEN
    ALTER TABLE form_submissions ADD COLUMN navegador VARCHAR(50);
  END IF;
END $$;

-- Criar índice para lead_id
CREATE INDEX IF NOT EXISTS idx_submissions_lead_id ON form_submissions(lead_id);

-- =====================================================
-- 5. TRIGGERS
-- =====================================================

-- Trigger para atualizar updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_leads_updated_at 
BEFORE UPDATE ON leads
FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Trigger para registrar histórico automaticamente
CREATE OR REPLACE FUNCTION registrar_historico_lead()
RETURNS TRIGGER AS $$
BEGIN
  -- Quando status muda para aprovado
  IF NEW.status_qualificacao = 'aprovado' AND 
     (OLD.status_qualificacao IS NULL OR OLD.status_qualificacao != 'aprovado') THEN
    INSERT INTO lead_historico (lead_id, tipo_evento, descricao, dados)
    VALUES (
      NEW.id, 
      'aprovacao', 
      'Lead aprovado na qualificação', 
      jsonb_build_object('pontuacao', NEW.pontuacao, 'nivel', NEW.nivel_qualificacao)
    );
  END IF;
  
  -- Quando status muda para reprovado
  IF NEW.status_qualificacao = 'reprovado' AND 
     (OLD.status_qualificacao IS NULL OR OLD.status_qualificacao != 'reprovado') THEN
    INSERT INTO lead_historico (lead_id, tipo_evento, descricao, dados)
    VALUES (
      NEW.id, 
      'reprovacao', 
      'Lead reprovado na qualificação', 
      jsonb_build_object('pontuacao', NEW.pontuacao, 'motivo', NEW.motivo_reprovacao)
    );
  END IF;
  
  -- Quando formulário é concluído
  IF NEW.formulario_concluido = TRUE AND 
     (OLD.formulario_concluido IS NULL OR OLD.formulario_concluido = FALSE) THEN
    INSERT INTO lead_historico (lead_id, tipo_evento, descricao)
    VALUES (NEW.id, 'formulario_concluido', 'Formulário de qualificação concluído');
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_historico_lead
AFTER UPDATE ON leads
FOR EACH ROW EXECUTE FUNCTION registrar_historico_lead();

-- =====================================================
-- 6. VIEWS
-- =====================================================

-- View: Dashboard de Leads
CREATE OR REPLACE VIEW leads_dashboard AS
SELECT 
  l.id,
  l.nome,
  l.telefone,
  l.email,
  l.origem,
  l.status_qualificacao,
  l.nivel_qualificacao,
  l.pontuacao,
  l.formulario_enviado,
  l.formulario_iniciado,
  l.formulario_concluido,
  l.whatsapp_id,
  l.ultima_interacao_em,
  l.prioridade,
  l.tags,
  l.created_at,
  
  -- Tempo desde última interação (em horas)
  EXTRACT(EPOCH FROM (NOW() - l.ultima_interacao_em)) / 3600 AS horas_desde_ultima_interacao,
  
  -- Status do formulário em texto
  CASE 
    WHEN l.formulario_concluido THEN 'Concluído'
    WHEN l.formulario_iniciado THEN 'Em Andamento'
    WHEN l.formulario_enviado THEN 'Aguardando Início'
    ELSE 'Sem Formulário'
  END AS status_formulario_texto,
  
  -- Badge visual
  CASE 
    WHEN l.nivel_qualificacao = 'hot' THEN '🔥 Hot Lead'
    WHEN l.nivel_qualificacao = 'warm' THEN '☀️ Warm Lead'
    WHEN l.nivel_qualificacao = 'cold' THEN '❄️ Cold Lead'
    ELSE '⏳ Pendente'
  END AS badge_visual,
  
  -- Última submissão
  fs.total_score AS ultima_pontuacao,
  fs.created_at AS data_ultima_submissao,
  
  -- Total de interações
  (SELECT COUNT(*) FROM lead_historico WHERE lead_id = l.id) AS total_interacoes

FROM leads l
LEFT JOIN LATERAL (
  SELECT total_score, created_at 
  FROM form_submissions 
  WHERE lead_id = l.id 
  ORDER BY created_at DESC 
  LIMIT 1
) fs ON true
WHERE l.deleted_at IS NULL;

-- View: Estatísticas gerais
CREATE OR REPLACE VIEW leads_estatisticas AS
SELECT 
  COUNT(*) as total_leads,
  COUNT(*) FILTER (WHERE status_qualificacao = 'aprovado') as aprovados,
  COUNT(*) FILTER (WHERE status_qualificacao = 'reprovado') as reprovados,
  COUNT(*) FILTER (WHERE status_qualificacao = 'pendente') as pendentes,
  
  COUNT(*) FILTER (WHERE nivel_qualificacao = 'hot') as hot_leads,
  COUNT(*) FILTER (WHERE nivel_qualificacao = 'warm') as warm_leads,
  COUNT(*) FILTER (WHERE nivel_qualificacao = 'cold') as cold_leads,
  
  COUNT(*) FILTER (WHERE formulario_enviado = TRUE AND formulario_concluido = FALSE) as formularios_pendentes,
  COUNT(*) FILTER (WHERE formulario_enviado = TRUE AND formulario_iniciado = FALSE) as nao_iniciados,
  
  ROUND(AVG(pontuacao) FILTER (WHERE pontuacao IS NOT NULL), 2) as pontuacao_media,
  
  ROUND(
    (COUNT(*) FILTER (WHERE formulario_concluido = TRUE)::DECIMAL / 
     NULLIF(COUNT(*) FILTER (WHERE formulario_enviado = TRUE), 0) * 100), 
    2
  ) as taxa_conversao_formulario,
  
  ROUND(
    (COUNT(*) FILTER (WHERE status_qualificacao = 'aprovado')::DECIMAL / 
     NULLIF(COUNT(*) FILTER (WHERE formulario_concluido = TRUE), 0) * 100), 
    2
  ) as taxa_aprovacao
  
FROM leads
WHERE deleted_at IS NULL;

-- =====================================================
-- 7. FUNÇÕES ÚTEIS
-- =====================================================

-- Função: Buscar lead por telefone
CREATE OR REPLACE FUNCTION buscar_lead_por_telefone(p_telefone TEXT)
RETURNS TABLE (
  id UUID,
  nome VARCHAR,
  telefone VARCHAR,
  status_qualificacao VARCHAR,
  pontuacao INTEGER,
  formulario_concluido BOOLEAN
) AS $$
BEGIN
  RETURN QUERY
  SELECT l.id, l.nome, l.telefone, l.status_qualificacao, l.pontuacao, l.formulario_concluido
  FROM leads l
  WHERE l.telefone_normalizado = p_telefone
  AND l.deleted_at IS NULL;
END;
$$ LANGUAGE plpgsql;

-- Função: Estatísticas por período
CREATE OR REPLACE FUNCTION leads_stats_periodo(dias INTEGER DEFAULT 30)
RETURNS TABLE (
  total_novos INTEGER,
  total_qualificados INTEGER,
  taxa_conversao NUMERIC
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    COUNT(*)::INTEGER as total_novos,
    COUNT(*) FILTER (WHERE status_qualificacao = 'aprovado')::INTEGER as total_qualificados,
    ROUND(
      COUNT(*) FILTER (WHERE status_qualificacao = 'aprovado')::NUMERIC / 
      NULLIF(COUNT(*), 0) * 100,
      2
    ) as taxa_conversao
  FROM leads
  WHERE created_at >= NOW() - (dias || ' days')::INTERVAL
  AND deleted_at IS NULL;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- 8. DADOS INICIAIS (OPCIONAL)
-- =====================================================

-- Inserir lead de exemplo (comentado - descomente se desejar)
/*
INSERT INTO leads (
  telefone,
  telefone_normalizado,
  nome,
  origem,
  status_qualificacao
) VALUES (
  '+55 11 99999-9999',
  '5511999999999',
  'Lead de Exemplo',
  'manual',
  'pendente'
) ON CONFLICT (telefone_normalizado) DO NOTHING;
*/

-- =====================================================
-- FIM DA MIGRAÇÃO
-- =====================================================

-- Verificar se tudo foi criado corretamente
DO $$
DECLARE
  tabelas_criadas INTEGER;
BEGIN
  SELECT COUNT(*) INTO tabelas_criadas
  FROM information_schema.tables
  WHERE table_schema = 'public'
  AND table_name IN ('leads', 'lead_historico', 'formulario_links');
  
  IF tabelas_criadas = 3 THEN
    RAISE NOTICE '✅ Migração concluída com sucesso! % tabelas criadas.', tabelas_criadas;
  ELSE
    RAISE WARNING '⚠️ Esperadas 3 tabelas, mas apenas % foram criadas.', tabelas_criadas;
  END IF;
END $$;
