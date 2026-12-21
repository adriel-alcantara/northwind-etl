select
    cd_produto       as cd_produto,
    nm_produto       as nm_produto,
    cd_fornecedor    as cd_fornecedor,
    fl_descontinuado as fl_descontinuado,
    qt_estoque       as qt_estoque,
    qt_pedido_compra as qt_pedido_compra
from
    {{ref('stg_produtos')}}

where
    fl_descontinuado = true
    and qt_pedido_compra > 0

order by
    cd_produto
