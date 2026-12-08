# Referências visuais do Lume

As 16 capturas JPEG mostram o Flo em telas de dia do ciclo, calendário mensal e anual, edição de menstruação, categorias de registro, tendências e configurações. Os hexadecimais abaixo são amostras dos pixels disponíveis. A compressão varia inclusive em áreas visualmente uniformes. A imagem não expõe família tipográfica, tamanhos em dp ou elevação na implementação original.

| Elemento nas capturas | Amostra ou leitura | Implementação no Lume |
| --- | --- | --- |
| Superfícies de calendário, gráficos e registro | Branco `#FFFFFF`, cinza `#F2F2F2` e superfície fria `#EEEFF1` | Branco e fundo creme `#FAF7F4` |
| Fundo da tela Hoje | Gradiente com amostras `#F8F2F2`, `#F4E0D9`, `#F1D5CA` | Gradiente pêssego e rosa `#F8E6EA` → `#F6EEE9` → `#F4E7DC` |
| Menstruação | Disco rosa `#FF597D`. O mês futuro usa contorno rosa suave | Rosa escuro `#B23F63` sólido no observado e tracejado na previsão |
| Janela fértil e ovulação | Algarismos verdes na janela. Amostras `#4B9793` e `#409192`. A ovulação recebe um anel | Petróleo `#256D67`, verde claro `#DCEFE9` e anéis de espessura diferente no dia de ovulação |
| Fase lútea | A tela Hoje combina fundo rosa-pêssego com um card informativo. A fase aparece sem preenchimento próprio no calendário | Lavanda `#E9E0F3` com texto `#5F4977` |
| Chips de humor e sintomas | Pílulas claras agrupadas em cartões. Amostras de fundo `#FFF6EF` e `#F8EBF5` | Chips com ícones, cores por categoria e indicação do estado selecionado |
| Tendências | Gráficos em cards brancos, texto escuro e contraste de pesos | Títulos em 16 a 28 dp, corpo em 14 dp e números em destaque. Cards de 22 dp, divisórias claras e elevação zero |

Nas capturas, os elementos usam uma fonte sem serifa, títulos fortes, corpo compacto, cantos arredondados e separação por superfícies. A barra inferior tem cinco destinos com ícones acima dos rótulos. Hoje aparece em alto contraste e notificações usam pontos coloridos. O Lume usa Material 3, com Hoje, Calendário e Análises na barra e Configurações no cabeçalho. Os valores de espaçamento da interface foram definidos no tema e nas telas para leitura em uma mão.
