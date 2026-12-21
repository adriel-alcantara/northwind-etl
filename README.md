# northwind-etl

Pipeline de dados da base Northwind em arquitetura medalhão. O Apache Hop copia a origem para a Bronze, e o dbt constrói a Silver e a Gold, com um modelo dimensional de vendas, testes e documentação. O Jenkins, incluído no `docker-compose.yml`, roda tudo em sequência, da ingestão à documentação.

```
Northwind (PostgreSQL) → Hop → bronze.raw_* → dbt → silver.stg_* → gold.ft_vendas e gold.dm_*
```

A documentação do dbt, com cada modelo, coluna e teste e o grafo de linhagem, está em [`docs/index.html`](docs/index.html). O arquivo abre direto no navegador; no GitHub, é preciso baixá-lo antes.

## Estrutura do repositório

```
northwind-etl/
├── docker-compose.yml        os três serviços: northwind, dw e jenkins
├── Jenkinsfile               as seis etapas do pipeline
├── .env.example              o modelo do .env, com usuários, senhas e portas
├── docker/
│   ├── northwind/            a base Northwind, com a licença
│   ├── dw/                   os schemas bronze, silver e gold e a extensão unaccent
│   └── jenkins/              a imagem do Jenkins, com o Hop e o dbt, e a configuração como código
├── hop/
│   ├── 1.bronze/northwind/   os pipelines get_tabelas e ingestao_tabelas e o workflow wkf_bronze
│   ├── metadata/rdbms/       as conexões com a origem e com o DW, só com variáveis
│   └── ambientes/            o modelo do environment do Hop, com as senhas a preencher
├── dbt/
│   ├── models/silver/        as sources da Bronze e os modelos stg_
│   ├── models/gold/          a ft_vendas e as dimensões dm_
│   ├── models/audits/        as views de auditoria
│   ├── macros/               normalize_text, generate_sk, audit_columns e generate_schema_name
│   ├── tests/generic/        os seis testes genéricos próprios
│   ├── tests/singular/       a conciliação com a Bronze e o fechamento do frete por pedido
│   ├── seeds/                o de-para de países
│   └── scripts/              o load_env.ps1, que carrega o .env no PowerShell
└── docs/index.html           a documentação do dbt, num arquivo só
```

## Como executar

Para rodar o pipeline completo no Jenkins, bastam o [Git](https://git-scm.com/downloads) e o [Docker Desktop](https://www.docker.com/products/docker-desktop/) (ou o Docker Engine com o plugin Compose). Para rodar as etapas fora do Jenkins, também são necessários o [Apache Hop 2.20.0](https://hop.apache.org/download/) e o Python 3.10 ou mais recente.

### 1. Subir o ambiente
1. Clone o repositório e entre na pasta:
   ```shell
   git clone https://github.com/adriel-alcantara/northwind-etl.git
   cd northwind-etl
   ```
   Não baixe o ZIP do GitHub: o Jenkins executa os commits da pasta `.git`, que o ZIP não traz.
2. Crie o `.env` a partir do modelo e defina as senhas, inclusive a do administrador do Jenkins:
   ```shell
   cp .env.example .env
   ```
   Evite o caractere `$` nas senhas: o Docker Compose lê o `$` do `.env` como o início de uma variável, e a senha chegaria alterada aos serviços.
3. Suba os serviços:
   ```shell
   docker compose up -d --wait
   ```
   Na primeira subida, o `northwind` carrega a base (`docker/northwind/northwind.sql`), o `dw` cria os schemas `bronze`, `silver` e `gold` (`docker/dw/init.sql`) e o Docker monta a imagem do Jenkins, que baixa cerca de 800 MB e pode levar uns 15 minutos, conforme a conexão. Para subir só os bancos, use `docker compose up -d --wait northwind dw`.

| Serviço | Papel | Porta no host | Banco |
|---|---|---|---|
| `northwind` | origem (banco transacional Northwind) | 55432 | `northwind` |
| `dw` | destino (data warehouse) | 55433 | `dw` |
| `jenkins` | orquestração, com o Hop e o dbt | 8081 | |

Usuários, senhas e portas ficam no `.env`. Para recriar os bancos do zero, rode `docker compose down -v` e suba de novo; isso também apaga o histórico do Jenkins.

### 2. Rodar o pipeline no Jenkins
Abra http://localhost:8081, entre com o `JENKINS_ADMIN_USER` e a `JENKINS_ADMIN_PASSWORD` do `.env` e, no job `northwind-etl`, clique em **Construir agora** (*Build Now*). A execução passa pelas etapas Checkout, Ambiente, Ingestão, Testes, Transformação e Documentação. O log fica no console da execução, e a documentação gerada, nos artefatos.

O job também roda sozinho de hora em hora, das 6h às 18h, de segunda a sábado. A visão **Calendário**, ao lado da **All**, mostra as execuções passadas e as próximas.

O Jenkins clona a branch `main` do repositório local, então só executa o que já foi commitado. Uma mudança no `Jenkinsfile` ou em `docker/jenkins/` só vale depois de remontar a imagem, com `docker compose up -d --build jenkins`.

### 3. Rodar fora do Jenkins
As etapas são as mesmas do `Jenkinsfile`, na mesma ordem.
1. No Hop GUI, cadastre o projeto `NORTHWIND` com a pasta `hop/`. Copie `hop/ambientes/DEV.example.json` para `hop/ambientes/DEV.json`, preencha as senhas e cadastre no projeto o environment `DEV-NORTHWIND`, com o arquivo `${PROJECT_HOME}/ambientes/DEV.json`. Com esse environment, execute o workflow `1.bronze/northwind/workflows/wkf_bronze.hwf`.
2. Na pasta `dbt`, crie o ambiente virtual do Python, só na primeira vez:
   ```shell
   cd dbt
   python -m venv .venv
   .venv/Scripts/pip install -r requirements.txt
   ```
   No Linux e no macOS, o `pip` fica em `.venv/bin/pip`.
3. Ainda na pasta `dbt`, ative o ambiente, carregue as variáveis do `.env` com o `scripts/load_env.ps1` e rode as etapas:
   ```powershell
   .\.venv\Scripts\Activate.ps1
   .\scripts\load_env.ps1
   # instala os pacotes (dbt_utils)
   dbt deps
   # confere se a carga da Bronze é recente
   dbt source freshness
   # testa a Bronze
   dbt test --select "source:*" --indirect-selection cautious
   # constrói a Silver, a Gold e as auditorias, com os testes de cada modelo
   dbt build --exclude "source:*" --indirect-selection cautious
   # gera a documentação
   dbt docs generate --static
   ```
   O motivo do `--indirect-selection cautious` está nas Decisões, em Orquestração do pipeline. A documentação abre com `dbt docs serve`; para atualizar a versão do repositório, copie `dbt/target/static_index.html` para `docs/index.html`.

## Decisões

### Ambiente e arquitetura

#### D01. Ambiente em Docker Compose
A origem e o data warehouse rodam em dois contêineres PostgreSQL separados, definidos no `docker-compose.yml` da raiz do repositório. A base vem do `northwind.sql` do repositório [pthom/northwind_psql](https://github.com/pthom/northwind_psql), fixado no commit `cd0ef28` e guardado em `docker/northwind/` com a licença. Um único comando sobe os dois bancos em qualquer máquina, sem depender do repositório externo, e o banco analítico fica separado do transacional. O compose do próprio pthom/northwind_psql não foi usado porque não sobe com a imagem atual do PostgreSQL.

#### D02. Bronze no Apache Hop; Silver e Gold no dbt
O Hop copia as quatro tabelas da origem para o schema `bronze`, com o prefixo `raw_` e sem regra de negócio. No dbt, as `raw_` são declaradas como *sources* e lidas com `source()`; limpeza, tipagem e nomes de negócio começam na Silver. Desse jeito, a Bronze continua sendo uma cópia fiel da origem, pode ser testada antes de qualquer transformação e aparece na linhagem do dbt docs.

#### D03. Schemas com nome fixo no dbt
A macro `generate_schema_name` foi sobrescrita para gravar os modelos exatamente nos schemas `silver`, `gold` e `audits`. Por padrão, o dbt juntaria o schema do *target* ao da camada, como em `public_silver`. Com um único ambiente, o nome fixo é mais claro para quem consome os dados. Se vários desenvolvedores dividissem o mesmo banco, o padrão do dbt seria melhor, porque isola os schemas de cada um.

#### D04. Carga completa, sem materialização incremental
Todos os modelos são reconstruídos por completo a cada execução. A origem não tem data de inclusão ou de alteração que sirva de *watermark* para uma carga incremental, e o volume é pequeno. A carga completa é mais simples e fica sempre igual à origem.

#### D05. Escopo da Gold
A Gold tem só o modelo dimensional de vendas: `ft_vendas`, `dm_cliente`, `dm_produto` e `dm_calendario`. É o menor conjunto de objetos que cobre a análise de vendas. Tabelas agregadas e histórico das dimensões ficaram para as evoluções.

#### D06. Versão fixa do PostgreSQL
Os dois contêineres usam a imagem `postgres:17`, e não a `latest`, que muda de versão sem aviso. Foi isso que quebrou o compose do repositório de origem: a partir da versão 18, a imagem grava os dados em `/var/lib/postgresql` e encerra o contêiner quando encontra um volume no caminho antigo, `/var/lib/postgresql/data`. A 17 é madura, tem suporte até novembro de 2029 e usa o caminho tradicional. Com a versão fixa, uma atualização passa a ser uma decisão explícita.

### Bronze

#### D07. Bronze orientada por metadados
Um único pipeline genérico carrega todas as tabelas:
1. O `get_tabelas.hpl` lê no catálogo da origem (`pg_class` e `pg_attribute`) a estrutura das tabelas listadas na consulta.
2. Recria cada `bronze.raw_<tabela>` com os mesmos tipos.
3. Chama o `ingestao_tabelas.hpl` uma vez por tabela, com o parâmetro `p_tabela`.

O workflow `wkf_bronze.hwf` executa a carga e termina com erro se qualquer tabela falhar. Incluir uma tabela é só acrescentar o nome à lista, sem pipeline novo. Um nome da lista que não exista na origem é ignorado sem erro.

A estrutura vem do catálogo, e não do DDL gerado pelo Hop, porque o Hop converteria `date` em `timestamp`. A cópia foi conferida contra a origem: as quatro tabelas têm as mesmas linhas (91 clientes, 830 pedidos, 2.155 itens e 77 produtos), o mesmo conteúdo e os mesmos tipos de coluna.

#### D08. Coluna de controle `dh_carga_bronze`
Além das colunas da origem, cada `raw_` recebe a `dh_carga_bronze` (`timestamptz`), com a data e hora de início da carga da tabela. O valor vem do transform Get system info (System date (fixed)) e é o mesmo em todas as linhas da carga; um `default now()` na coluna mudaria a cada lote gravado. A coluna não altera nenhum dado da origem e é o que o `dbt source freshness` usa para medir o atraso da carga. O tipo tem fuso horário porque, num `timestamp` sem fuso, o horário de Brasília seria lido como UTC nesse cálculo.

#### D09. Credenciais do Hop fora do Git
As conexões do Hop (`hop/metadata/rdbms/`) só usam variáveis, como `${v_dw_host}` e `${v_dw_password}`. Localmente, elas vêm do environment `hop/ambientes/DEV.json`, que fica fora do Git; o repositório traz o modelo `DEV.example.json`, com as senhas a preencher. É o padrão de projetos e environments do Hop, e outro ambiente usa as mesmas conexões trocando só esse arquivo.

O custo é manter as senhas em dois arquivos locais: o `.env`, do Docker e do dbt, e o `DEV.json`, do Hop. No contêiner do Jenkins, o `hop-run` roda sem environment, e as variáveis `v_*` vêm do próprio contêiner, definidas no compose a partir do `.env`.

#### D10. Bronze recriada a cada carga; Silver materializada como tabela
A cada carga, o `get_tabelas.hpl` apaga e recria cada `raw_` com a estrutura atual da origem (`drop table if exists` seguido de `create table`). A Bronze acompanha uma coluna nova, removida ou com outro tipo sem manutenção, e, como a carga já é completa, nada se perde.

Isso exige a Silver materializada como tabela: o PostgreSQL não apaga uma tabela que tenha views dependentes, e um `drop ... cascade` levaria a Silver junto. Com a Silver em tabela, nada no banco depende das `raw_`, e uma carga da Bronze que falhe no meio não altera a Silver nem a Gold. Nesse caso, as `raw_` que ainda não tinham sido carregadas ficam vazias até a próxima carga.

#### D11. Testes e freshness das sources
A Bronze é recriada sem chave primária nem restrição de nulo, então só os testes garantem o que a Silver e a Gold pressupõem. As sources testam:
- as chaves, únicas e preenchidas; em `raw_order_details`, a combinação de `order_id` e `product_id`, com o `dbt_utils.unique_combination_of_columns`;
- o `discontinued` com 0 ou 1, que a Silver converte em booleano;
- no máximo duas casas decimais nos preços, no desconto e no frete, que a Silver converte em `decimal(10,2)`.

Uma chave duplicada multiplicaria linhas nos joins sem erro nenhum, e uma casa decimal a mais seria arredondada sem aviso. Se um desses testes falhar, a Silver e a Gold não são construídas. Os demais testes ficam na Silver e na Gold, sobre o dado já tratado, para não verificar a mesma coisa duas vezes.

O `dbt source freshness` mede a idade da carga pela `dh_carga_bronze`: avisa com mais de 24 horas e falha com mais de 48, limites pensados para pelo menos uma carga por dia.

### Silver

#### D12. Nomes na Silver
Os modelos da Silver têm o prefixo `stg_` e nome em português (`stg_clientes`, `stg_pedidos`, `stg_itens_pedido` e `stg_produtos`), e os seeds, o prefixo `seeds_`. As colunas usam snake_case com um prefixo de tipo, e a Gold segue o mesmo padrão:

| Prefixo | Tipo | Prefixo | Tipo |
|---|---|---|---|
| `cd_` | código | `dt_` | data |
| `nm_` | nome | `dh_` | data e hora |
| `ds_` | descrição | `vl_` | valor |
| `sg_` | sigla | `qt_` | quantidade |
| `nr_` | número | `pc_` | percentual |
| `fl_` | indicador | `sk_` | chave substituta, na Gold |

O prefixo mostra o tipo da coluna pelo nome, e os nomes em português facilitam o uso por quem consome os dados. Só a estrutura foi traduzida: o conteúdo continua em inglês, como na origem, porque traduzir países, cargos e embalagens exigiria manter tabelas de tradução.

#### D13. Tipagem da Silver
Toda coluna da Silver tem o tipo escrito com `cast`:

| Tipo na Silver | Colunas |
|---|---|
| `decimal(10,2)` | frete, preços e desconto, que chegam como `real` |
| `integer` | códigos e quantidades, que chegam como `smallint` |
| `boolean` | indicadores de produto descontinuado e de pedido enviado |
| `date` e `timestamptz` | datas |
| `varchar(n)` | textos, com o tamanho da origem |

Uma mudança de tipo na origem não muda o tipo da Silver, e o tipo de cada coluna fica visível no modelo. O `integer` evita estouro em cálculos e em códigos acima de 32.767, o limite do `smallint`.

Fica um risco conhecido: no PostgreSQL, o `cast` para `varchar(n)` corta o excesso sem erro, e a padronização de texto pode aumentar um valor, porque o `ß` vira `SS` e o `æ` vira `AE`. Hoje nenhum valor tratado passa do tamanho da origem, mas seis colunas já têm valores no limite, e um `ß` nelas seria cortado sem aviso.

#### D14. Padronização de texto
Todas as colunas de texto passam pela mesma macro, a `normalize_text`, que:
- troca qualquer sequência de espaços, tabulações ou quebras de linha por um espaço;
- apara as pontas;
- remove os acentos;
- converte para maiúsculas;
- transforma texto vazio em nulo.

Uma regra única para todo texto é simples de manter e já resolve os espaços em excesso e parte das divergências de nome. Os acentos saem pela função `unaccent`, a única das três formas avaliadas que trata o `ß` e o `æ`: com `translate()` ou `normalize()`, ficaria TAUCHERSTRAßE em vez de TAUCHERSTRASSE.

A extensão é criada pelo `docker/dw/init.sql`, como os schemas, porque criá-la pelo dbt exigiria que o usuário do dbt pudesse criar extensões, permissão que um banco de cliente normalmente não concede. Campos com regra própria, como e-mail, CPF ou CNPJ, teriam macros específicas, mas as quatro tabelas não têm campos assim.

#### D15. Padronização dos países
O seed `seeds_de_para_paises` traz só as abreviações encontradas: UK, que vira UNITED KINGDOM, e USA, que vira UNITED STATES. Os outros países seguem como vêm, padronizados pela macro de texto. A base está em inglês, e a padronização só precisa resolver as exceções; listar os 21 países, traduzidos, criaria mais uma tabela para manter. Todo nome de país por extenso, em inglês, tem pelo menos 4 letras, então um teste de aviso acusa qualquer país com até 3 letras depois do de-para, sinal de uma abreviação nova.

#### D16. Colunas de auditoria
Todo modelo da Silver termina com as duas colunas da macro `audit_columns`: `dh_carga_silver` (`timestamptz`), com a data e hora em que o dbt gravou o registro, e `cd_execucao_dbt` (`uuid`), o `invocation_id` da execução, o mesmo que o dbt registra no `target/run_results.json`. Com elas, cada registro aponta para o log da execução que o gravou. A macro recebe a camada como parâmetro, e a Gold usa a mesma regra, com `dh_carga_gold`. A `dh_carga_bronze` fica só na Bronze, onde o freshness a usa; como a Silver é recriada inteira a cada execução, repeti-la ali não acrescentaria nada.

### Gold

#### D17. Chaves da Gold
A `dm_cliente` e a `dm_produto` têm chave substituta (`sk_cliente` e `sk_produto`): o hash md5 do código de origem, calculado pela macro `generate_sk` com o `dbt_utils.generate_surrogate_key` e convertido para `varchar(32)`. A fato usa a mesma macro sobre os códigos de cada item, então a regra fica num lugar só e as duas pontas sempre se ligam.

O hash foi preferido a uma sequência com `row_number()` porque gera sempre a mesma chave para o mesmo código, mesmo com as tabelas recriadas a cada execução; uma sequência mudaria quando um registro novo entrasse no meio da ordem. Com o histórico das dimensões, previsto nas evoluções, a chave passaria a incluir o início da vigência de cada versão, e a fato buscaria a versão válida na data do pedido.

A `dm_calendario` usa a própria data como chave (`sk_data`), que já é estável e é a coluna que o Power BI usa para marcar a tabela de calendário. A fato se liga a ela por três datas: do pedido, de entrega prevista e de envio. É a mesma dimensão em três papéis (*role-playing*): no Power BI, o relacionamento pela data do pedido fica ativo, e os outros dois ficam inativos, usados com `USERELATIONSHIP`.

#### D18. Grão e métricas da fato
A `ft_vendas` tem um registro por item de pedido e guarda o número do pedido (`cd_pedido`) como dimensão degenerada, para contar pedidos, além das três datas e do indicador `fl_enviado`. As métricas são:

| Coluna | Tipo | O que é |
|---|---|---|
| `qt_vendida` | `integer` | a quantidade vendida |
| `vl_bruto` | `decimal(10,2)` | o preço praticado no item vezes a quantidade |
| `vl_desconto` | `decimal(10,2)` | o valor bruto vezes o percentual de desconto, arredondado em centavos item a item |
| `vl_liquido` | `decimal(10,2)` | o valor bruto menos o desconto, sem o frete |
| `vl_frete_rateado` | `decimal(10,2)` | a parte do item no frete do pedido |
| `vl_liquido_com_frete` | `decimal(10,2)` | o valor líquido mais o frete rateado |

Com o desconto arredondado item a item, cada linha fecha em centavos, como numa nota fiscal, e a soma das linhas é o total; a diferença para o cálculo sem arredondar é de 0,28 em 88.665,83 de desconto.

O frete fica fora do `vl_liquido` porque, dividido entre os itens, faria o valor de um produto depender do frete do pedido e de quantos itens vieram junto; o valor com frete tem coluna própria.

A fato também guarda o preço unitário praticado e o percentual de desconto, que mostram de onde vêm os valores, mas não devem ser somados: no Power BI, ficam como "Não resumir". O `fl_enviado` vem pronto da `stg_pedidos`, onde é calculado a partir da data de envio, para que todo modelo que use os pedidos siga a mesma regra.

#### D19. Rateio do frete por item
O frete pertence ao pedido e, repetido em cada item, seria multiplicado na soma. Ele é dividido igualmente entre os itens, truncado em centavos, e o item de menor código de produto recebe a diferença, como a primeira parcela de uma compra parcelada: um frete de 10,00 em 3 itens fica 3,34, 3,33 e 3,33. Em 402 pedidos, todos os itens recebem o mesmo valor; nos outros 428, o primeiro item recebe de 1 a 4 centavos a mais. A soma dos itens fecha com o frete em cada um dos 830 pedidos (64.942,69 no total). A divisão igual foi preferida ao rateio proporcional ao valor do item por ser mais simples de explicar. Dividir com mais casas decimais não resolveria: como 32,38 ÷ 3 é uma dízima, 157 pedidos deixariam de fechar.

#### D20. Calendário
A `dm_calendario` é gerada com o `generate_series` do PostgreSQL, com um registro por dia, da data do primeiro pedido à última data de entrega prevista: 708 dias, de 04/07/1996 a 11/06/1998. Ir até a entrega prevista, e não só até o último pedido (06/05/1998), cobre as três datas da fato e permite analisar o prazo de entrega; 37 pedidos foram enviados depois da data prevista. Como o período sai dos próprios pedidos, o calendário acompanha os dados sem ajuste manual.

Os atributos solicitados ficam nestas colunas:

| Atributo | Coluna |
|---|---|
| data | `sk_data` |
| ano | `nr_ano` |
| trimestre | `nr_trimestre` |
| mês | `nr_mes` |
| nome do mês | `ds_mes` |
| dia da semana | `nr_dia_semana` e `ds_dia_semana` |
| indicador de fim de semana | `fl_fim_de_semana` |

Os nomes de mês e de dia estão em português, com acento, e o domingo é o dia 1 da semana. Além dessas colunas, há siglas e formatos de exibição, como `sg_mes`, `ds_mes_ano` e `ds_data_dia_semana`, e números para ordenar e filtrar, como `nr_ano_mes`. A semana do ano ficou de fora: não foi pedida, e a regra para numerá-la varia entre padrões.

#### D21. Atributos das dimensões
A `dm_cliente` traz todos os atributos do cliente da Silver. O cliente é uma empresa, então o nome dela fica em `nm_empresa`, e a pessoa de contato, em `nm_contato`; um `nm_cliente` deixaria a dúvida. A `dm_produto` traz a descrição e o preço atual do produto, sem as quantidades em estoque, em pedido de compra e de ponto de reposição, que mudam a cada carga e pareceriam um atributo fixo do produto. Também ficaram de fora os códigos de fornecedor e de categoria, que apontam para tabelas fora do escopo e, sem os nomes, não descrevem o produto. Essas colunas continuam na `stg_produtos`.

#### D22. Vendas sem cliente ou produto válido
As dimensões não têm um registro -1 (membro desconhecido). Os testes da Silver que garantem o cliente e o produto de cada venda (`not_null` e `relationships` em `stg_pedidos.cd_cliente` e `relationships` em `stg_itens_pedido.cd_produto`) têm severidade de erro. Se um deles falhar, o dbt pula a `ft_vendas`, que continua com a carga anterior até o dado ser corrigido. A fato nunca recebe uma venda sem correspondência nas dimensões, então um -1 nunca seria usado.

O lado ruim é que, enquanto o dado não for corrigido, nenhuma venda nova chega à Gold, e não só a do pedido com problema. Se a área de negócio preferir que a carga continue, o caminho é passar esses três testes para aviso e criar o registro -1, com NAO INFORMADO, para que essas vendas entrem na fato e apareçam nos avisos. Hoje nenhuma venda está nessa situação.

### Qualidade e documentação

#### D23. Testes customizados
Além dos testes do dbt e do dbt_utils, o projeto tem seis testes genéricos próprios, em `tests/generic`, e dois singulares, em `tests/singular`:

| Teste | O que verifica |
|---|---|
| `positive_value` | quantidade vendida, preço do item e preço atual do produto maiores que zero |
| `not_before_column` | data de envio e data de entrega prevista não anteriores à data do pedido |
| `not_far_future_date` | data do pedido no máximo 1 dia à frente da data atual |
| `normalized_text` | as 20 colunas de texto da Silver iguais ao resultado da macro `normalize_text` |
| `max_decimal_places` | preços, desconto e frete da Bronze com no máximo duas casas decimais |
| `must_be_empty` | auditoria sem registros, com severidade de aviso |
| `assert_ft_vendas_concilia_com_bronze` | itens (2.155), quantidade vendida (51.317), valor bruto (1.354.458,59) e frete (64.942,69) da `ft_vendas` iguais aos da Bronze |
| `assert_ft_vendas_frete_fecha_por_pedido` | soma do frete rateado dos itens igual ao frete de cada um dos 830 pedidos |

Um teste genérico dá nome à regra e serve para várias colunas. Quando a regra já existe num pacote, o projeto usa a do pacote, como a faixa de 0 a 1 do desconto, com o `dbt_utils.accepted_range`.

O `normalized_text` e o `max_decimal_places` transformam em verificação permanente os dois tratamentos principais da Silver: o primeiro acusa um texto que escape da padronização, e o segundo, um valor que a conversão para `decimal(10,2)` arredondaria, o que a conciliação não pegaria, porque converte a Bronze do mesmo jeito.

A conciliação não tem tolerância: com `decimal(10,2)`, as somas são exatas, e um centavo de diferença já indica erro. O teste por pedido pega o erro de rateio que o total esconderia, quando a sobra de um pedido compensa a falta em outro.

#### D24. Auditorias
As inconsistências mantidas de propósito ficam listadas em views no schema `audits`, uma por inconsistência:

| View | Registros | Teste |
|---|---|---|
| `audit_nomes_divergentes` | 16 pedidos | `must_be_empty`, com aviso |
| `audit_descontos_fora_do_padrao` | 8 itens | `must_be_empty`, com aviso |
| `audit_precos_divergentes` | 662 itens | sem teste |
| `audit_descontinuados_com_compra` | 1 produto | `must_be_empty`, com aviso |

Cada uma é montada como relatório para quem vai corrigir o dado: traz os nomes ao lado dos códigos, sai ordenada por data e pedido, e as colunas comparadas levam a origem no nome, como `vl_preco_venda` e `vl_preco_cadastro`. Por serem views, mostram sempre o dado atual da Silver, sem ocupar espaço.

O aviso do `must_be_empty` mostra, a cada `dbt build`, quantos registros continuam na lista, sem interromper a carga, já que são valores mantidos de propósito. A auditoria de preços não tem teste, porque a diferença é histórico de preço, e um aviso que nunca some acostuma a equipe a ignorar avisos.

Para rodar só parte da Silver, é preciso incluir os modelos dependentes com `+`, como em `dbt build --select stg_pedidos+`: ao recriar uma tabela, o dbt apaga com `cascade` as views que dependem dela.

#### D25. Documentação do dbt
Todas as tabelas e colunas das três camadas têm descrição nos YAML. Na Bronze, a descrição conta como o dado chega da origem e as particularidades encontradas na análise; na Silver, a coluna de origem e o tratamento aplicado, para quem consulta não precisar abrir o SQL; na Gold, o significado para a análise e as colunas que não devem ser somadas. As descrições não trazem contagens, que mudam com os dados; os números ficam neste README.

A documentação é gerada a cada execução do pipeline e guardada nos artefatos do Jenkins. A versão estática, de `dbt docs generate --static`, também fica versionada em `docs/index.html`: um arquivo único, com o projeto e o catálogo do banco embutidos, que abre no navegador sem subir o ambiente e já está na pasta que o GitHub Pages publica. Como é um retrato da última geração, ela precisa ser gerada de novo depois de qualquer mudança nos modelos ou nos YAML. No `.gitattributes`, o arquivo está marcado como gerado (`linguist-generated`), para o GitHub não mostrá-lo nos diffs.

### Orquestração

#### D26. Orquestração do pipeline
O `Jenkinsfile` executa as etapas sempre nesta ordem, cada uma chamando o Hop ou o dbt diretamente, e a primeira falha interrompe a execução:

| Etapa | O que roda |
|---|---|
| Checkout | clone da branch `main` do repositório local |
| Ambiente | `dbt deps` e `dbt debug` |
| Ingestão | o workflow `wkf_bronze.hwf`, pelo `hop-run` |
| Testes | `dbt source freshness` e os 14 testes das sources |
| Transformação | `dbt build` da Silver, da Gold e das auditorias, com os outros 90 testes |
| Documentação | `dbt docs generate --static` |

O Jenkins já faz esse controle e mostra o log, a duração e o resultado de cada etapa, então um script em Python por cima só repetiria o trabalho. No Hop, o dbt viraria um comando de shell dentro de um workflow, e o Airflow seria mais uma plataforma para subir e manter, para seis etapas. O `hop-run` recebe a pasta do projeto pela opção `-pl`, que registra o projeto do Hop só em memória.

Os testes da Bronze rodam antes de qualquer transformação. O teste de conciliação lê a Bronze e a `ft_vendas`, então só pode rodar depois que a Gold é reconstruída. É por causa dele que os dois comandos usam `--indirect-selection cautious`. Com essa opção, o `--select` só leva um teste quando todos os modelos e sources que ele lê estão selecionados, e o `--exclude` só tira um teste quando todos estão excluídos. No padrão do dbt (`eager`), basta um deles:

| Comando | Com `eager`, o padrão | Com `cautious` |
|---|---|---|
| `dbt test --select "source:*"` | roda a conciliação contra a Gold da execução anterior | roda só os 14 testes das sources |
| `dbt build --exclude "source:*"` | deixa a conciliação de fora | roda a conciliação depois da `ft_vendas` |

Com o `eager`, se a origem mudasse, a conciliação falharia na etapa de testes e bloquearia justamente a transformação que atualizaria a Gold.

#### D27. Jenkins no Docker
O `docker-compose.yml` tem um terceiro serviço, `jenkins`, com imagem própria (`docker/jenkins/Dockerfile`): o Jenkins LTS, o cliente do Apache Hop 2.20.0, com o checksum oficial conferido no build, e o dbt nas versões do `dbt/requirements.txt`. Quem clona o repositório tem o pipeline completo com um `docker compose up`, sem instalar o Hop nem o dbt. A configuração do Jenkins também é código (`docker/jenkins/casc.yaml`, com o plugin Configuration as Code): o administrador vem do `.env`, o assistente de instalação fica desligado e o job `northwind-etl` é criado na inicialização. O Jenkins é recriado igual a partir do repositório, sem passos manuais, e só responde em `localhost`.

O contêiner recebe só a pasta `.git` do repositório, em modo leitura, e executa exatamente o que foi commitado, como um servidor de integração contínua:
- não enxerga o `.env` nem o `DEV.json`; as conexões do Hop leem as variáveis `v_*` do ambiente do contêiner e acessam os bancos pela rede interna do compose;
- o clone é feito com o git de linha de comando, e o `Jenkinsfile` é copiado para a imagem, porque o repositório usa o formato SHA-256 do Git e o plugin git do Jenkins, baseado no JGit, só aceita hashes SHA-1. Por isso, uma mudança no `Jenkinsfile` só vale depois de remontar a imagem;
- cada execução começa de uma pasta vazia, mostra na descrição o commit executado e não roda junto com outra;
- a ingestão é repetida uma vez em caso de falha, o que é seguro porque a Bronze é recriada, e a execução para depois de 30 minutos.

#### D28. Agendamento e calendário das execuções
O job roda de hora em hora, das 6h às 18h, de segunda a sábado, no horário de Brasília (`0 6-18 * * 1-6`, com `TZ=America/Sao_Paulo`), num total de 13 cargas por dia. O agendamento fica no `casc.yaml`, e não num `triggers` do `Jenkinsfile`: o Jenkins recria o job a cada inicialização, e um agendamento declarado no `Jenkinsfile` só volta a valer depois da primeira execução.

A visão Calendário (plugin Calendar View) mostra por semana as execuções passadas, com o resultado, e as próximas agendadas. O histórico guarda as últimas 200 execuções, cerca de duas semanas e meia de calendário, e os artefatos só das últimas 30, porque cada um inclui a documentação, de cerca de 3 MB. Como cada carga recria as tabelas, uma consulta feita no minuto da carga pode encontrar uma tabela sendo recriada.

## Inconsistências encontradas e tratamento

Antes da Silver, as tabelas `raw_` foram analisadas quanto a chaves, duplicidade, integridade entre tabelas, domínios, datas, valores numéricos e textos. Não havia chaves duplicadas, linhas repetidas, registros órfãos, pedidos sem itens, valores zerados ou negativos, envios anteriores ao pedido nem problemas de codificação de caracteres. Nos testes abaixo, a severidade de erro interrompe a carga, e a de aviso só mostra quantos registros se enquadram.

| Inconsistência | Tratamento | Verificação |
| --- | --- | --- |
| Valores em ponto flutuante | Conversão para `decimal(10,2)` | `max_decimal_places` nas sources (erro) |
| Espaços em excesso nos textos | Macro `normalize_text` | `normalized_text` (erro) |
| Nome do cliente diferente entre o cadastro e o pedido | Macro `normalize_text`; as divergências restantes são mantidas | `normalized_text` (erro) e `audit_nomes_divergentes` (aviso) |
| País com padrão misto | *Seed* `seeds_de_para_paises` | País com até 3 letras (aviso) |
| Região preenchida só em alguns países | Mantida, com a padronização de texto | `normalized_text` (erro) |
| Nulos que representam ausência de informação | Mantidos; na data de envio, com o indicador `fl_enviado` | `not_null` só nas colunas obrigatórias (erro) |
| Descontos fora do padrão comercial | Mantidos | `accepted_range` de 0 a 1 (erro) e `audit_descontos_fora_do_padrao` (aviso) |
| Preço do item diferente do preço atual do produto | Mantido, como histórico de preço | `audit_precos_divergentes`, sem teste |
| Produto descontinuado com compra em aberto | Mantido | `audit_descontinuados_com_compra` (aviso) |
| Telefone e fax em formatos diferentes | Mantidos no formato da origem, com a padronização de texto | `normalized_text` (erro) |

### I01. Valores em ponto flutuante
O preço unitário (`raw_order_details` e `raw_products`), o frete (`raw_orders`) e o desconto (`raw_order_details`) chegam como `real`, um tipo de ponto flutuante que guarda uma aproximação binária do valor. O desconto de 0,15 fica armazenado como 0,15000000596046448, e a soma do valor bruto dos itens dá 1.354.458,590441227 em vez de 1.354.458,59. A Silver converte esses campos para `decimal(10,2)`, em que valores e somas são exatos em centavos. Nenhum valor da origem tem mais de duas casas decimais, então a conversão não altera nada; o `max_decimal_places` falha se um dia chegar um valor que a conversão arredondaria.

### I02. Espaços em excesso nos textos
Há espaços duplos no nome do cliente WOLZA ("Wolski  Zajazd"), nos endereços dos clientes ANTON, BERGS e CONSH, repetidos em 28 pedidos, e na embalagem do produto 36 ("24 - 250 g  jars"). O espaço a mais faz o mesmo valor aparecer como dois em filtros, agrupamentos e comparações. A macro `normalize_text`, aplicada a todos os textos da Silver, apara as pontas e troca espaços repetidos por um só.

### I03. Nome do cliente diferente entre o cadastro e o pedido
Em 34 pedidos de 5 clientes, o nome de entrega do pedido difere do nome no cadastro. Em GALED ("Galería del gastrónomo" e "Galería del gastronómo"), TRADH ("Tradição" e "Tradiçao") e WOLZA (o espaço duplo), a diferença é de acento ou de espaço, e a padronização iguala as duas grafias nos 18 pedidos, sem precisar escolher uma. Em ALFKI ("Alfreds" e "Alfred's") e BLONP ("Blondesddsl père et fils" e "Blondel père et fils"), as letras são outras, e definir a grafia correta cabe à área de negócio. Esses 16 pedidos ficam na `audit_nomes_divergentes` e, confirmada a grafia, podem ser corrigidos com um seed de-para. As vendas não são afetadas, porque a `ft_vendas` se liga ao cliente pelo código, e o nome vem da `dm_cliente`. A acentuação também varia entre os registros ("München" tem acento; "Sao Paulo", não), e a padronização remove todos os acentos.

### I04. País com padrão misto
"UK" e "USA" aparecem abreviados, e os outros 19 países, por extenso, tanto no cadastro de clientes quanto no país de entrega dos pedidos. O seed `seeds_de_para_paises` troca as duas abreviações por UNITED KINGDOM e UNITED STATES. Por ser um CSV versionado, uma abreviação nova entra com uma linha no arquivo, sem mudar o SQL. Os testes `stg_clientes_pais_sem_abreviacao` e `stg_pedidos_pais_entrega_sem_abreviacao` avisam se aparecer um país com até 3 letras.

### I05. Região preenchida só em alguns países
Dos 91 clientes, 60 não têm região. O campo aparece nos clientes dos Estados Unidos, do Brasil, da Venezuela e do Canadá, além de um cliente da Irlanda e um do Reino Unido, ora como sigla ("BC", "SP"), ora como nome ("Québec", "Lara"). O nulo indica que o endereço daquele país não usa região, e não falta de informação, então o campo fica como vem, só com a padronização de texto. Unificar siglas e nomes exigiria um de-para das regiões de cada país, validado pela área de negócio.

### I06. Nulos que representam ausência de informação
O cliente HUNGO (Cork, Irlanda) não tem código postal, nem os seus 19 pedidos; 22 clientes não têm fax; e 21 pedidos não têm data de envio, todos de 08/04 a 06/05/1998, ainda não enviados quando a base termina. Esses nulos são ausência real da informação, e não erro, e ficam como estão: um valor padrão, como NAO INFORMADO ou uma data fictícia, se misturaria aos valores reais em filtros, contagens e cálculos de prazo. Para o envio, a `stg_pedidos` tem o indicador `fl_enviado`, que separa os pedidos enviados sem depender do nulo e nunca é nulo. O `not_null` fica só nas colunas obrigatórias, e os testes das colunas que aceitam nulo ignoram os nulos.

### I07. Descontos fora do padrão comercial
Os descontos seguem faixas de 5%, de 0 a 25%, exceto em 8 itens do pedido 11077 (cliente RATTC, 06/05/1998), com 1%, 2%, 3%, 4% e 6%. Foram os descontos dados na venda e compõem o valor líquido; trocá-los pela faixa mais próxima mudaria o faturamento registrado. Eles ficam como estão e são listados na `audit_descontos_fora_do_padrao`, para a área comercial confirmar se foram exceções autorizadas. Já um desconto fora da faixa de 0 a 1, que seria impossível, interrompe a carga.

### I08. Preço do item diferente do preço atual do produto
O preço de `raw_products` é o de tabela atual, e o de `raw_order_details`, o praticado na venda. Ao todo, 662 itens saíram por um preço diferente do atual: 404 em 1996, em média 20% abaixo, e 258 em 1997. Em 1998, todos saíram pelo preço atual. Não é erro, e sim histórico de preço, então a fato usa o preço do item; recalcular as vendas antigas com o preço atual mudaria o faturamento do passado. As diferenças ficam na `audit_precos_divergentes`, sem teste, porque são esperadas.

### I09. Produto descontinuado com compra em aberto
O produto Chang (código 2) está marcado como descontinuado, mas tem 40 unidades em pedido de compra. É um assunto de estoque, fora da análise de vendas, e não altera nenhum valor vendido. Ele fica listado na `audit_descontinuados_com_compra`, com o código do fornecedor, com quem a compra em aberto deve ser tratada.

### I10. Telefone e fax em formatos diferentes
Os telefones dos 91 clientes têm 20 formatos, de 7 a 11 dígitos, e nenhum traz o código do país. Cada país segue a própria convenção, como "(171) 555-0297" no Reino Unido e "20.16.10.16" na França, e o formato varia até dentro do mesmo país quando o código de área muda de tamanho, como na Alemanha ("030-0074321" e "0241-039123"). O fax segue o formato do telefone em 68 dos 69 clientes que o têm. Como o telefone não entra na análise de vendas, ele fica no formato da origem, só com a padronização de texto. Manter só os dígitos não criaria um padrão, porque a quantidade de dígitos continuaria variando, e o padrão internacional E.164 exigiria o código e as regras de discagem de cada país, validados pela área de negócio.

### Observações sem tratamento
- Os clientes FISSA e PARIS não têm pedidos. Eles estão na `dm_cliente`, sem linhas na fato.
- Não há pedidos aos sábados e domingos; os fins de semana aparecem na `dm_calendario` sem vendas.
- Os códigos de funcionário, transportadora, fornecedor e categoria apontam para tabelas fora do escopo e ficam só como códigos.
- Alguns textos já vêm abreviados da origem para caber no tamanho da coluna, como "I. de Margarita" e "50 bags x 30 sausgs.".

## Evoluções futuras

- Lista de tabelas da Bronze numa tabela de controle, com indicador de ativa, e erro quando uma tabela da lista não existir na origem.
- Conciliação de linhas entre a origem e a Bronze ao fim de cada carga, com o resultado gravado numa tabela de log.
- Carga incremental, se a origem passar a ter colunas de controle de alteração.
- Histórico das dimensões de cliente e produto (SCD tipo 2), com *snapshots* do dbt.
- Tabelas de categorias e de fornecedores na Bronze e na Silver, para levar os nomes da categoria e do fornecedor à `dm_produto`.
- Tabelas agregadas para os painéis mais usados e um painel de vendas no Power BI, declarado no dbt como *exposure*, para aparecer na linhagem do dbt docs.
- *Model contracts* do dbt na Silver e na Gold, para que um valor maior que o tamanho da coluna faça a execução falhar em vez de ser cortado.
- *Unit tests* do dbt para as regras de cálculo da `ft_vendas`. Com dados de entrada fictícios, como um frete de 10,00 em 3 itens, eles confirmariam o rateio de 3,34, 3,33 e 3,33 sem depender da base.
- Consultas de análise versionadas como *analyses* do dbt, como o faturamento por ano e trimestre e os produtos mais vendidos.
- Descrições dos YAML gravadas como comentários das tabelas e colunas no PostgreSQL (`persist_docs`), para aparecerem em qualquer ferramenta que leia o banco.
- Documentação do dbt publicada no GitHub Pages, a partir da pasta `docs/`, para abrir por um link.
- Log das execuções do dbt numa tabela, gravado por um *hook* `on-run-end`, com o `cd_execucao_dbt`, o resultado e a duração de cada modelo e teste.
- Telefone e fax no padrão internacional E.164, com um seed do código de cada país e as regras de discagem validadas pela área de negócio.
- No Jenkins: aviso por e-mail ou chat quando uma execução agendada falhar, resultados dos testes do dbt como relatório JUnit, execução em agentes separados do controlador e checkout pelo plugin git quando o JGit aceitar repositórios SHA-256.

## Créditos

- Base Northwind adaptada para PostgreSQL: [pthom/northwind_psql](https://github.com/pthom/northwind_psql) (commit `cd0ef28`), distribuída sob a Microsoft Public License (Ms-PL). A cópia da licença está em [`docker/northwind/LICENSE`](docker/northwind/LICENSE).
