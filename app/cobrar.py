import streamlit as st
from db import get_connection

def mostrar_cobrar():
    mesa = st.session_state.mesa_seleccionada
    usuario = st.session_state.usuario

    st.markdown(f"### 🧾 Cobrar — Mesa {mesa['numero']}")
    st.markdown("---")

    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT 
                mi.nombre,
                pi.cantidad,
                pi.precio_con_iva,
                pi.cantidad * pi.precio_con_iva AS subtotal
            FROM operacion.pedido p
            JOIN operacion.pedido_item pi ON p.id_pedido = pi.id_pedido
            JOIN menu.menu_item mi ON pi.id_menu_item = mi.id_menu_item
            WHERE p.id_comanda = ?
        """, mesa['comanda'])
        items = cursor.fetchall()
        conn.close()
    except Exception as e:
        st.error(f"Error cargando comanda: {e}")
        return

    if not items:
        st.warning("Esta comanda no tiene items.")
        if st.button("← Regresar"):
            st.session_state.vista = None
            st.rerun()
        return

    total_con_iva = 0
    for nombre, cantidad, precio, subtotal in items:
        col1, col2, col3 = st.columns([4, 1, 2])
        with col1:
            st.write(nombre)
        with col2:
            st.write(f"x{cantidad}")
        with col3:
            st.write(f"${float(subtotal):.2f}")
        total_con_iva += float(subtotal)

    st.markdown("---")
    subtotal_sin_iva = round(total_con_iva / 1.16, 2)
    iva              = round(total_con_iva - subtotal_sin_iva, 2)
    propina_sugerida = round(total_con_iva * 0.10, 2)

    col1, col2 = st.columns(2)
    with col1:
        st.metric("Subtotal", f"${subtotal_sin_iva:.2f}")
        st.metric("IVA 16%", f"${iva:.2f}")
    with col2:
        st.metric("Total", f"${total_con_iva:.2f}")
        st.metric("Propina sugerida (10%)", f"${propina_sugerida:.2f}")

    st.markdown("<br>", unsafe_allow_html=True)

    metodo = st.selectbox("Método de pago", options=["efectivo", "tarjeta", "transferencia"])
    propina_real = st.number_input("Propina real ($)", min_value=0.0, value=float(propina_sugerida), step=10.0)

    st.markdown("<br>", unsafe_allow_html=True)

    col1, col2 = st.columns([3, 1])
    with col1:
        if st.button("✅ Cobrar", use_container_width=True):
            _guardar_cobro(mesa, usuario, subtotal_sin_iva, iva, propina_sugerida, propina_real, total_con_iva, metodo)
    with col2:
        if st.button("← Regresar", use_container_width=True):
            st.session_state.vista = None
            st.rerun()

def _guardar_cobro(mesa, usuario, subtotal, iva, propina_sugerida, propina_real, total, metodo):
    try:
        conn   = get_connection()
        cursor = conn.cursor()

        cursor.execute("""
            INSERT INTO operacion.cuenta
                (id_comanda, subtotal, iva, propina_sugerida, propina_real, 
                 total, metodo_pago, estado, cobrada_en, id_cajero)
            VALUES (?, ?, ?, ?, ?, ?, ?, 'cobrada', SYSDATETIMEOFFSET(), ?)
        """, mesa['comanda'], subtotal, iva, propina_sugerida, propina_real, total, metodo, usuario['id'])

        cursor.execute("""
            UPDATE operacion.comanda
            SET estado = 'cobrada', cerrada_en = SYSDATETIMEOFFSET()
            WHERE id_comanda = ?
        """, mesa['comanda'])

        conn.commit()
        conn.close()

        st.success(f"✅ Mesa {mesa['numero']} cobrada — ${total:.2f} en {metodo}")
        st.session_state.vista = None
        st.session_state.mesa_seleccionada = None
        st.balloons()
        st.rerun()

    except Exception as e:
        st.error(f"Error al cobrar: {e}")