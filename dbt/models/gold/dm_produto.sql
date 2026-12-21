select
    cast({{dbt_utils.generate_surrogate_key(['cd_produto'])}} as varchar(32)) as sk_produto,
    cd_produto,
    nm_produto,
    ds_embalagem,
    vl_preco_atual,
    fl_descontinuado,
    {{audit_columns('gold')}}
from
    {{ref('stg_produtos')}}