# Lume

Diário de ciclo menstrual em Flutter para Android e iOS, em português do Brasil. O Lume funciona offline. Riverpod conecta a interface ao Drift e ao motor de previsão. A árvore completa dos arquivos versionados está em [ARVORE.md](ARVORE.md).

## Executar

Com o Flutter estável, um Android SDK ou Xcode e um dispositivo disponível:

```bash
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <dispositivo>
```

Para rodar o fluxo de integração em um Android conectado:

```bash
flutter test integration_test/lume_flow_test.dart -d <dispositivo>
```

O teste usa um banco SQLite em memória e registros fictícios. O aplicativo usa um banco SQLite no diretório de suporte privado do aparelho. O código Drift gerado está versionado. Após modificar as tabelas, execute `dart run build_runner build`.

## Arquitetura

| Camada | Responsabilidade |
| --- | --- |
| `lib/core/` | Tema Material 3 e aritmética de datas civis |
| `lib/domain/` | Entidades e motor de duração, ovulação, temperatura e tendência horária |
| `lib/data/` | Esquema Drift com ciclos, registros e perfil. O salvar altera os dados e recalcula os ciclos na mesma transação |
| `lib/presentation/` | Onboarding, painel diário, calendário, histórico, ajustes e observação reativa |

Cada novo início registrado fecha o ciclo anterior. Seu último dia é a véspera de `endDate`, que fica vazio enquanto o ciclo estiver ativo. A configuração inicial registra o primeiro dia informado. A duração média informada serve à projeção de fluxo. No calendário, a edição em lote altera o fluxo e preserva observações, LH, temperatura e demais dados.

## Modelo

- A duração usa pesos lineares de recência para 3 a 6 ciclos entre 21 e 40 dias. Sem três ciclos elegíveis, usa a duração informada na configuração ou 28 dias.
- A ovulação de calendário usa o dia `C − L`, com o dia do início de fluxo numerado como 1. A fase lútea padrão dura 14 dias e pode ser calibrada com ciclos completos com LH ou indício térmico.
- Entre sinais concorrentes, a prioridade é LH pico, LH positivo e muco clara de ovo. O modelo usa o ponto médio de 30 horas do intervalo solicitado. Se o horário estiver ausente, usa o meio-dia local para representar a observação.
- A regra térmica exige seis leituras em dias consecutivos seguidas de três leituras diárias, cada uma pelo menos 0,2 °C acima da maior das seis. O modelo usa o dia anterior à primeira alta como referência retrospectiva e encerra a janela na terceira leitura alta.
- A curva usa os pontos e faixas da especificação com interpolação cúbica suave dentro de cada faixa. Os valores no calendário usam o meio-dia de referência ou o horário atual em Hoje. O seletor permite consultar as amostras horárias.

O PDF fornecido serviu como referência fisiológica. Os limites numéricos e a regra de recalibração seguem os valores do pedido quando diferem do PDF. O cálculo horário é uma interpolação educativa. As fontes descrevem associações populacionais por dia e biomarcadores indiretos. As estimativas do Lume têm incerteza e não substituem orientação médica ou contracepção.

- [Wilcox, Weinberg e Baird, 1995](https://doi.org/10.1056/NEJM199512073332301)
- [Wilcox, Dunson e Baird, 2000](https://doi.org/10.1136/bmj.321.7271.1259)
- [Colombo e Masarotto, 2000](https://www.demographic-research.org/volumes/vol3/5/)
- [ASRM, Optimizing natural fertility](https://www.asrm.org/practice-guidance/practice-committee-documents/optimizing-natural-fertility-a-committee-opinion-2021/)

A leitura visual dos anexos e a aplicação no tema estão em [REFERENCIAS_VISUAIS.md](REFERENCIAS_VISUAIS.md).

## Inteligência do ciclo

O catálogo de registros agrupa fluxo, sexo e libido, humor, sintomas, secreções, digestão, testes, atividade física e outros registros. Água e peso se juntam à temperatura basal e às notas. O Drift armazena os dados do diário na tabela existente, com um payload versionado. Registros da versão anterior continuam legíveis.

O `CycleIntelligenceEngine` usa a duração do ciclo e a ovulação calculadas pelo motor existente. A nova curva horária retorna um índice educativo de 0 a 100 e a janela de referência de 120 horas antes a 24 horas depois da ovulação estimada. As curvas hormonais simulam perfis relativos de estrogênio, progesterona e LH. Os picos lúteos acompanham a duração estimada ou registrada dessa fase. As curvas têm escala de 0 a 100, sem correspondência com concentrações laboratoriais.

Sugestões de planejamento são opcionais. Os sinais pessoais exigem registros em pelo menos três ciclos completos, ao longo de três meses. O sinal de desaceleração exige desconforto ou baixa energia nos últimos quatro dias. O de disposição exige relatos explícitos em dias parecidos dos ciclos, alinhados pela ovulação estimada, e considera registros de baixa energia nessas mesmas janelas. Um dia sem registro representa falta de observação. Esses sinais ajudam a refletir sobre a rotina, sem inferir capacidade cognitiva ou desempenho.

O painel Hoje apresenta o índice horário e abre o planejador. No planejador, é possível explorar os dias de um ciclo e avançar para ciclos estimados. O calendário oferece visualizações mensal e anual. As análises reúnem os últimos seis ciclos completos e destacam registros recorrentes de humor e sintomas por fase.

O diário tem busca sem acentos, navegação entre datas e salvamento automático. Seleções são gravadas ao toque. Campos de texto e métricas são gravados após uma pausa breve na digitação ou ao sair da tela. Se a gravação falhar, o estado da edição fica disponível para tentar novamente.

A fonte [Outfit](https://github.com/google/fonts/tree/main/ofl/outfit) é incluída no app para uso offline, com sua licença OFL.

- [Endotext, The Normal Menstrual Cycle and the Control of Ovulation](https://www.ncbi.nlm.nih.gov/books/NBK279054/)
- [Jang, Zhang e Elfenbein, 2025](https://doi.org/10.1371/journal.pone.0318576)
