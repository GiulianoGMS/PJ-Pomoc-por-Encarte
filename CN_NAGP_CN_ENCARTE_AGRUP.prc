CREATE OR REPLACE PROCEDURE NAGP_CN_ENCARTE_AGRUP (psSeqEncarte  NUMBER,
                                                   pdIndRepFam   VARCHAR2,
                                                   pdIndRepSim   VARCHAR2) IS
                                                   
 psSequencial NUMBER(10);
         psIndRepFam VARCHAR2(1);
         psIndRepSim VARCHAR2(1);

BEGIN
  
  psIndRepFam := CASE WHEN pdIndRepFam = 'Não' THEN 'N' ELSE 'S' END;
  psIndRepSim := CASE WHEN pdIndRepSim = 'Não' THEN 'N' ELSE 'S' END;
  
  ---////////// LOOP grupo
  ---////////// Loop para gerar a Promocao por Grupo ///////////
  FOR gru IN (SELECT DISTINCT NROAGRUPAMENTO, DTAINICIO perINI, DTAFIM perFIM FROM NAGV_BASE_CN_ENCARTE_AGRUP T 
               WHERE T.SEQENCARTE = psSeqEncarte
                  -- Este not exists evita duplicidades
                 AND NOT EXISTS(SELECT 1 FROM MFL_REGRAINCENTIVO X WHERE X.DESCRICAO = T.DESC_PROMOC AND X.STATUS = 'A'))
  
  LOOP  
    
  ---////////// LOOP CAPA
  ---////////// Insere a capa da promocao ///////////
  
  FOR capa IN (SELECT NULL SEQPROMOCPDV, CODPROMOCAO, DTAINICIO, DTAFIM, DESC_PROMOC, 'A' STATUS
                 FROM (SELECT DISTINCT SEQENCARTE CODPROMOCAO, T.DTAINICIO, T.DTAFIM, DESC_PROMOC
                         FROM NAGV_BASE_CN_ENCARTE_AGRUP T 
                        WHERE 1=1 
                          AND T.SEQENCARTE     = psSeqEncarte
                          AND T.NROAGRUPAMENTO = gru.nroagrupamento
                          AND T.DTAINICIO      = gru.perINI
                          AND T.DTAFIM         = gru.perFIM
                          -- Este not exists evita duplicidades
                          AND NOT EXISTS(SELECT 1 FROM MFL_REGRAINCENTIVO X WHERE X.DESCRICAO = T.DESC_PROMOC AND X.STATUS = 'A')))
                          
  LOOP
  
   SELECT SEQUENCIA + 1
     INTO psSequencial
     FROM GE_SEQUENCIA 
    WHERE NOMETABELA = 'MFL_REGRAINCENTIVO';
  
  --=== Insert da Capa da Regra de Incentivo
  
    INSERT INTO MFL_REGRAINCENTIVO (
      SEQREGRA, DESCRICAO, TIPOREGRA, TIPOFATURAMENTO, INDVERIFICALISTA, TIPOVERIFICACAO, TIPOAPLICACAO,
      VLRMINIMO, VLRMAXIMO, QTDMINPRODUTO, TIPOVERIFQTDE, PERCINCENTIVO, PRAZOADICIONAL, GERADESCONTO,
      ACUMULAPONTO, USUALTERACAO, DTTALTERACAO, STATUS, INDREPLICACAO, DTAINICIO, DTAFIM,
      INDGEROUREPLICACAO, INDAPLICASUGERE, TIPOVERIFPROD, TIPOVERIFCLI, TIPODESCPRODUTO, INDAPENASMARCA,
      INDPRAZOMAXCLI, NROBASEEXPORTACAO, INDQTDECONSIDERAR, NROACORDO, NROEMPRESAACORDO, NROEMPRESA,
      INDUTILCSSEMACORDO, SEQCCACORDOASSOC, INDTODOSGRUPCLIPRODESPECIAL, INDGERAVLRDESCNF,
      INDCONSISTEIMPOSTO, APPORIGEM, INDCONTROLAVERBAPDV, INDGERAPERCDESCNF, DTAHORAEXPORTACAO,
      SEQTIPOCREDITO, SEQENCARTE, SEQREGRAORIGEM, CODPARCEIRO, QTDELIMITEGERAL
      
  ) VALUES (
  
    psSequencial, capa.DESC_PROMOC, 'F', 'T', 'N', 'E', 'V',
    0, 0, 0, 'I', 0, 0, 'S',
    'N', 'ENCARTE', SYSDATE, 'A', 'S',
    capa.DTAINICIO, capa.DTAFIM,
    NULL, NULL, 'T', NULL, 'N', 'N', 'N',
    NULL, 'A', NULL, NULL, 601, 'N',
    NULL, NULL, NULL, NULL, 1, NULL, 'N',
    NULL, NULL, NULL, NULL, NULL, 1
  );

  ---////////// Loop ITEM
  ---////////// Insere os itens da promocao de acordo com o codpromocao da capa ///////////

  FOR item IN (SELECT BS.*, ROWNUM SEQITEMPROMOC FROM (   
   -- 1.: Se nao estiver marcado para replicar FAMILIA nem SIMILAR
     SELECT DISTINCT T.SEQFAMILIA, T.SEQPRODUTO , PRECOBASE, PRECO_CN
                           FROM NAGV_BASE_CN_ENCARTE_AGRUP T INNER JOIN MAP_PRODUTO P ON P.SEQPRODUTO = T.SEQPRODUTO AND psIndRepFam = 'N' AND psIndRepSim = 'N'
                          WHERE 1=1 AND T.SEQENCARTE = psSeqEncarte
                            AND T.DTAINICIO   = gru.perINI
                            AND T.DTAFIM      = gru.perFIM
                            AND T.NROAGRUPAMENTO = gru.NroAgrupamento
  UNION   
     -- 2.: Se estiver marcado para replicar apenas FAMILIA
     SELECT DISTINCT T.SEQFAMILIA, NVL(P.SEQPRODUTO, T.SEQPRODUTO) SEQPRODUTO, PRECOBASE, PRECO_CN
                           FROM NAGV_BASE_CN_ENCARTE_AGRUP T INNER JOIN MAP_PRODUTO P ON T.SEQFAMILIA = P.SEQFAMILIA AND psIndRepFam = 'S' AND psIndRepSim = 'N'
                          WHERE 1=1 AND T.SEQENCARTE = psSeqEncarte
                            AND T.DTAINICIO   = gru.perINI
                            AND T.DTAFIM      = gru.perFIM
                            AND T.NROAGRUPAMENTO = gru.NroAgrupamento

  UNION 
     -- 3.: Se estiver marcado para replicar apenas SIMILAR
     SELECT DISTINCT NVL(PP.SEQFAMILIA,T.SEQFAMILIA), NVL(S.SEQPRODUTO, T.SEQPRODUTO) SEQPRODUTO, PRECOBASE, PRECO_CN
                           FROM NAGV_BASE_CN_ENCARTE_AGRUP T LEFT JOIN MAP_PRODSIMILAR S ON S.SEQSIMILARIDADE = T.SEQSIMILARIDADE AND psIndRepFam = 'N' AND psIndRepSim = 'S'
                                                             LEFT JOIN MAP_PRODUTO PP ON PP.SEQPRODUTO = S.SEQPRODUTO
                          WHERE 1=1 AND T.SEQENCARTE = psSeqEncarte
                            AND T.DTAINICIO   = gru.perINI
                            AND T.DTAFIM      = gru.perFIM
                            AND T.NROAGRUPAMENTO = gru.NroAgrupamento
                            AND NOT EXISTS (SELECT 1 FROM MAP_SIMILARIDADE SM WHERE SM.SEQSIMILARIDADE = S.SEQSIMILARIDADE AND SM.TIPOSIMILARIDADE != 'S')
                          
  UNION 
     -- 4.: Se estiver marcado para replicar FAMILIA E SIMILAR
     SELECT DISTINCT NVL(PP.SEQFAMILIA, T.SEQFAMILIA), NVL(P.SEQPRODUTO, X.SEQPRODUTO) SEQPRODUTO, PRECOBASE, PRECO_CN
                           FROM NAGV_BASE_CN_ENCARTE_AGRUP T INNER JOIN MAP_PRODUTO X ON X.SEQFAMILIA = T.SEQFAMILIA AND psIndRepFam = 'S'
                                                       LEFT JOIN MAP_PRODSIMILAR S ON S.SEQPRODUTO = X.SEQPRODUTO  AND psIndRepSim = 'S'
                                                       LEFT JOIN MAP_PRODSIMILAR P ON P.SEQSIMILARIDADE = S.SEQSIMILARIDADE AND 1=1
                                                       LEFT JOIN MAP_PRODUTO PP ON PP.SEQPRODUTO = P.SEQPRODUTO
                          WHERE 1=1 AND T.SEQENCARTE = psSeqEncarte
                            AND T.NROAGRUPAMENTO = gru.NroAgrupamento
                            AND T.DTAINICIO   = gru.perINI
                            AND T.DTAFIM      = gru.perFIM
                            AND NOT EXISTS (SELECT 1 FROM MAP_SIMILARIDADE SM WHERE SM.SEQSIMILARIDADE = P.SEQSIMILARIDADE AND SM.TIPOSIMILARIDADE != 'S')) BS)
    LOOP
      
    INSERT INTO MFL_REGRAPRODUTOPDV (
    SEQREGRA, SEQPRODUTO, QTDEMBALAGEM, STATUS, PERCINCENTIVOPROD, PRECOINCENTIVOEMB,
    INDREPLICACAO, INDGEROUREPLICACAO, NROBASEEXPORTACAO, PRECOBASE, USUALTPRECOBASE,
    DTAALTPRECOBASE, QUANTIDADE, INDEXIBEEMB, INDVLRREFACORDPROM, VLRLIVREREFACORDPROM
    
  ) VALUES (
  
      psSequencial, item.SEQPRODUTO, 1, 'A', NULL, item.PRECO_CN,
      'S', NULL, NULL, item.PRECOBASE, NULL,
      NULL, NULL, NULL, NULL, NULL
  );
  
    END LOOP; -- Loop Item_Loja
    
   DELETE FROM MFL_REGRAPRODUTOPDV Z WHERE Z.SEQREGRA = psSequencial AND NVL(Z.PRECOINCENTIVOEMB,0) = 0;
    
    ---////////// Loop LOJA
   ---////////// Insere as lojas ///////////
   
   FOR emp IN (SELECT DISTINCT psSequencial CODPROMOCAO, T.NROEMPRESA CODLOJA
                 FROM NAGV_BASE_CN_ENCARTE_AGRUP T
                WHERE T.SEQENCARTE = psSeqEncarte
                  AND T.NROAGRUPAMENTO = gru.NroAgrupamento
                  AND T.DTAINICIO   = gru.perINI 
                  AND T.DTAFIM      = gru.perFIM)
                  
   LOOP
     
   INSERT INTO MAD_REGRAEMPRESA (
    SEQREGRA, NROEMPRESA, STATUS, DTAALTERACAO, USUALTERACAO,
    INDREPLICACAO, INDGEROUREPLICACAO, NROBASEEXPORTACAO
    
  ) VALUES (
  
      psSequencial, emp.CODLOJA, 'A', SYSDATE, 'ENCARTE',
      'S', NULL, NULL
  );
  
   END LOOP; -- Loop de lojas
  
   ---////////// Loop Forma de Pagamento
   
  FOR form IN (SELECT * FROM MRL_FORMAPAGTO F WHERE F.NROFORMAPAGTO IN (92,93,24))
   
  LOOP
    
  INSERT INTO MAD_REGRAFORMAPAGTO (
    SEQREGRA, NROFORMAPAGTO, STATUS, DTAALTERACAO, USUALTERACAO,
    INDREPLICACAO, INDGEROUREPLICACAO, NROBASEEXPORTACAO
    
  ) VALUES (
  
      psSequencial, form.NROFORMAPAGTO, 'A', SYSDATE, 'ENCARTE',
      'S', NULL, NULL
  );
  
  END LOOP; -- Loop Forma Pagto
  
  ---////////// Loop Segmento
  
  FOR seg IN (SELECT DISTINCT EEE.NROSEGMENTO FROM NAGV_BASE_CN_ENCARTE_AGRUP XXX INNER JOIN MAX_EMPRESASEG EEE ON EEE.NROEMPRESA = XXX.NROEMPRESA AND EEE.STATUS = 'A'
               WHERE XXX.SEQENCARTE = psSeqEncarte AND XXX.NROAGRUPAMENTO = gru.Nroagrupamento)
               
    LOOP
  
  INSERT INTO MAD_REGRASEGMENTO (
    SEQREGRA, NROSEGMENTO, STATUS, DTAALTERACAO, USUALTERACAO,
    INDREPLICACAO, INDGEROUREPLICACAO, NROBASEEXPORTACAO
  ) VALUES (
      psSequencial, seg.Nrosegmento, 'A', SYSDATE, 'ENCARTE',
      'S', NULL, NULL
  );
  
  IF SQL%ROWCOUNT > 0 THEN
  
  UPDATE GE_SEQUENCIA SET SEQUENCIA = psSequencial
    WHERE NOMETABELA = 'MFL_REGRAINCENTIVO';
  
  END IF;
  
  END LOOP; -- Termina Loop Segmento
  
  END LOOP; -- Termina Capa
  
  END LOOP; -- Termina loop de grupo
  
END;

