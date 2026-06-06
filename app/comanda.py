import streamlit as st
from db import get_connection

def mostrar_nueva_comanda():
    mesa = st.session_state.mesa_seleccionada
    usuario = st.session_state.usuario

    st.markdown(f"### 🍽️ Nueva comanda — Mesa {mesa['numero']}")
    st.markdown("---")

    # Modo de la comanda
    modo = st.radio(
        "Tipo de servicio",
        options=["En sitio", "Para llevar"],
        horizontal=True
    )
    modo_codigo = "A" if modo == "En sitio" else "B"

    st.markdown("<br>", unsafe_allow_html=True)

    # Cargar menú agrupado por categoría
    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT 
                c.nombre AS categoria,
                m.id_menu_item,
                m.nombre,
                s.precio_con_iva
            FROM menu.menu_item m
            JOIN menu.categoria_menu c ON m.id_categoria = c.id_categoria
            JOIN menu.menu_item_sucursal s ON m.id_menu_item = s.id_menu_item
            WHERE s.id_sucursal = '00000000-0000-0000-0000-000000000020'
              AND s.disponible = 1
              AND m.activo_global = 1
            ORDER BY c.orden_display, m.nombre
        """)
        items = cursor.fetchall()
        conn.close()
    except Exception as e:
        st.error(f"Error cargando menú: {e}")
        return

    # Inicializar carrito en session_state
    if "carrito" not in st.session_state:
        st.session_state.carrito = {}

    # Agrupar por categoría
    categorias = {}
    for categoria, id_item, nombre, precio in items:
        if categoria not in categorias:
            categorias[categoria] = []
        categorias[categoria].append((str(id_item), nombre, precio))

    # Mostrar menú por categoría
    for categoria, productos in categorias.items():
        st.markdown(f"**{categoria}**")
        for id_item, nombre, precio in productos:
            col1, col2, col3 = st.columns([4, 2, 2])
            with col1:
                st.write(nombre)
            with col2:
                st.write(f"${precio:.2f}")
            with col3:
                cantidad = st.number_input(
                    "cant",
                    min_value=0,
                    max_value=20,
                    value=st.session_state.carrito.get(id_item, {}).get('cantidad', 0),
                    key=f"item_{id_item}",
                    label_visibility="collapsed"
                )
                if cantidad > 0:
                    st.session_state.carrito[id_item] = {
                        'nombre': nombre,
                        'precio': float(precio),
                        'cantidad': cantidad
                    }
                elif id_item in st.session_state.carrito:
                    del st.session_state.carrito[id_item]
        st.markdown("---")

    # Resumen del carrito
    if st.session_state.carrito:
        st.markdown("#### 🧾 Resumen")
        total = 0
        for id_item, item in st.session_state.carrito.items():
            subtotal = item['precio'] * item['cantidad']
            total += subtotal
            st.write(f"{item['cantidad']}x {item['nombre']} — ${subtotal:.2f}")
        st.markdown(f"**Total: ${total:.2f}**")
        st.markdown("<br>", unsafe_allow_html=True)

        if st.button("✅ Enviar comanda", use_container_width=True):
            _guardar_comanda(mesa, usuario, modo_codigo)
    else:
        st.info("Agrega productos para continuar")

    st.markdown("<br>", unsafe_allow_html=True)
    if st.button("← Regresar"):
        st.session_state.carrito = {}
        st.session_state.vista = None
        st.rerun()

def _guardar_comanda(mesa, usuario, modo):
    try:
        conn   = get_connection()
        cursor = conn.cursor()

        # Buscar turno activo
        cursor.execute("""
            SELECT id_instancia FROM plataforma.turno_instancia
            WHERE id_sucursal = '00000000-0000-0000-0000-000000000020'
              AND estado = 'abierto'
        """)
        turno = cursor.fetchone()

        if not turno:
            st.error("No hay turno activo. Pide al gerente que abra el turno.")
            conn.close()
            return

        id_instancia = turno[0]

        # Crear comanda
        cursor.execute("""
            INSERT INTO operacion.comanda 
                (id_mesa, id_sucursal, id_instancia_turno, id_mesero, estado, modo)
            OUTPUT INSERTED.id_comanda
            VALUES (?, '00000000-0000-0000-0000-000000000020', ?, ?, 'abierta', ?)
        """, mesa['id'], id_instancia, usuario['id'], modo)
        id_comanda = str(cursor.fetchone()[0])

        # Crear pedido
        cursor.execute("""
            INSERT INTO operacion.pedido
                (id_comanda, id_mesero_confirma, estado)
            OUTPUT INSERTED.id_pedido
            VALUES (?, ?, 'pendiente')
        """, id_comanda, usuario['id'])
        id_pedido = str(cursor.fetchone()[0])

        # Insertar items
        for id_item, item in st.session_state.carrito.items():
            precio_sin_iva = round(item['precio'] / 1.16, 2)
            cursor.execute("""
                INSERT INTO operacion.pedido_item
                    (id_pedido, id_menu_item, cantidad, precio_unitario, precio_con_iva)
                VALUES (?, ?, ?, ?, ?)
            """, id_pedido, id_item, item['cantidad'], precio_sin_iva, item['precio'])

        conn.commit()
        conn.close()

        st.success(f"¡Comanda enviada! Mesa {mesa['numero']} ocupada.")
        st.session_state.carrito = {}
        st.session_state.vista = None
        st.session_state.mesa_seleccionada = None
        st.rerun()

    except Exception as e:
        st.error(f"Error guardando comanda: {e}")