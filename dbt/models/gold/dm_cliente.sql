select
    cast({{dbt_utils.generate_surrogate_key(['cd_cliente'])}} as varchar(32)) as sk_cliente,
    cd_cliente,
    nm_empresa,
    nm_contato,
    ds_cargo_contato,
    ds_endereco,
    nm_cidade,
    nm_regiao,
    cd_postal,
    nm_pais,
    nr_telefone,
    nr_fax,
    {{audit_columns('gold')}}
from
    {{ref('stg_clientes')}}