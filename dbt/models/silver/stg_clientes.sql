{#
    Clientes da raw_customers, com os tratamentos:
    - textos padronizados pela macro normalize_text, porque a origem tem espaços duplos e acentuação
      irregular, que fazem o mesmo nome aparecer escrito de formas diferentes;
    - país por extenso pelo seeds_de_para_paises, porque UK e USA vêm abreviados e os demais países, por extenso;
    - tipos e tamanhos explícitos, iguais aos da origem;
    - nulos mantidos em região, código postal e fax, porque representam ausência da informação.
    O telefone e o fax seguem no formato de cada país, só com a padronização de texto.
#}

with cte_clientes as (
    select
        cast({{normalize_text('customer_id')}} as varchar(5))    as cd_cliente,
        cast({{normalize_text('company_name')}} as varchar(40))  as nm_empresa,
        cast({{normalize_text('contact_name')}} as varchar(30))  as nm_contato,
        cast({{normalize_text('contact_title')}} as varchar(30)) as ds_cargo_contato,
        cast({{normalize_text('address')}} as varchar(60))       as ds_endereco,
        cast({{normalize_text('city')}} as varchar(15))          as nm_cidade,
        cast({{normalize_text('region')}} as varchar(15))        as nm_regiao,
        cast({{normalize_text('postal_code')}} as varchar(10))   as cd_postal,
        {{normalize_text('country')}}                            as nm_pais_origem,
        cast({{normalize_text('phone')}} as varchar(24))         as nr_telefone,
        cast({{normalize_text('fax')}} as varchar(24))           as nr_fax
    from
        {{source('bronze', 'raw_customers')}}
),

cte_de_para_paises as (
    select
        *
    from
        {{ref('seeds_de_para_paises')}}
)

select
    clientes.cd_cliente,
    clientes.nm_empresa,
    clientes.nm_contato,
    clientes.ds_cargo_contato,
    clientes.ds_endereco,
    clientes.nm_cidade,
    clientes.nm_regiao,
    clientes.cd_postal,
    cast(coalesce(paises.nm_pais, clientes.nm_pais_origem) as varchar(15)) as nm_pais,
    clientes.nr_telefone,
    clientes.nr_fax,
    {{audit_columns('silver')}}
from
    cte_clientes as clientes

left join cte_de_para_paises as paises on paises.nm_pais_origem = clientes.nm_pais_origem