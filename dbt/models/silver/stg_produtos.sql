select
    cast(product_id as integer)                                  as cd_produto,
    cast({{normalize_text('product_name')}} as varchar(40))      as nm_produto,
    cast(supplier_id as integer)                                 as cd_fornecedor,
    cast(category_id as integer)                                 as cd_categoria,
    cast({{normalize_text('quantity_per_unit')}} as varchar(20)) as ds_embalagem,
    cast(unit_price as decimal(10,2))                            as vl_preco_atual,
    cast(units_in_stock as integer)                              as qt_estoque,
    cast(units_on_order as integer)                              as qt_pedido_compra,
    cast(reorder_level as integer)                               as qt_ponto_reposicao,
    cast(discontinued as boolean)                                as fl_descontinuado,
    {{audit_columns('silver')}}
from
    {{source('bronze', 'raw_products')}}