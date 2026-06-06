import streamlit as st
from db import get_connection

def mostrar_comensal():
    if "comensal_vista" not in st.session_state:
        st.session_state.comensal_vista = "seleccionar_mesa"
    if "comensal_mesa" not in st.session_state:
        st.session_state.comensal_mesa = None
    if "comensal_data" not in st.session_state:
        st.session_state.comensal_data = None

    if st.session_state.comensal_vista == "seleccionar_mesa":
        _seleccionar_mesa()
    elif st.session_state.comensal_vista == "identificarse":
        _identificarse()
    elif st.session_state.comensal_vista == "registro":
        _registro()
    elif st.session_state.comensal_vista == "confirmado":
        _confirmado()

def _seleccionar_mesa():
    st.markdown("<br>", unsafe_allow_html=True)
    st.markdown("# 🍽️ Mesa")
    st.markdown("### ¿En qué mesa estás?")
    st.markdown("<br>", unsafe_allow_html=True)

    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT m.id_mesa, m.numero, c.id_comanda
            FROM operacion.mesa m
            JOIN operacion.comanda c ON m.id_mesa = c.id_mesa
            WHERE m.id_sucursal = '00000000-0000-0000-0000-000000000020'
              AND c.estado NOT IN ('cobrada', 'cerrada')
              AND m.activa = 1
            ORDER BY m.numero
        """)
        mesas = cursor.fetchall()
        conn.close()
    except Exception as e:
        st.error(f"Error: {e}")
        return

    if not mesas:
        st.info("No hay mesas activas en este momento. Pide a tu mesero que abra la comanda.")
        if st.button("← Regresar"):
            st.session_state.flujo = None
            st.rerun()
        return

    opciones = {f"Mesa {numero}": (str(id_mesa), str(id_comanda)) for id_mesa, numero, id_comanda in mesas}
    seleccion = st.selectbox("Selecciona tu mesa", list(opciones.keys()))

    st.markdown("<br>", unsafe_allow_html=True)

    col1, col2 = st.columns([3, 1])
    with col1:
        if st.button("Continuar →", use_container_width=True):
            id_mesa, id_comanda = opciones[seleccion]
            numero = int(seleccion.split(" ")[1])
            st.session_state.comensal_mesa = {
                'id': id_mesa,
                'numero': numero,
                'comanda': id_comanda
            }
            st.session_state.comensal_vista = "identificarse"
            st.rerun()
    with col2:
        if st.button("← Regresar", use_container_width=True):
            st.session_state.flujo = None
            st.rerun()

def _identificarse():
    mesa = st.session_state.comensal_mesa
    st.markdown(f"### Mesa {mesa['numero']} — Identifícate")
    st.markdown("*Acumula puntos y recibe ofertas exclusivas*")
    st.markdown("<br>", unsafe_allow_html=True)

    whatsapp = st.text_input("Tu número de WhatsApp", placeholder="2221234567")
    st.markdown("<br>", unsafe_allow_html=True)

    col1, col2 = st.columns([3, 1])
    with col1:
        if st.button("Buscar →", use_container_width=True):
            if not whatsapp:
                st.warning("Ingresa tu número de WhatsApp")
            else:
                comensal = _buscar_comensal(whatsapp)
                if comensal:
                    _asociar_comensal(comensal['id'], mesa['comanda'])
                    st.session_state.comensal_data = comensal
                    st.session_state.comensal_vista = "confirmado"
                    st.rerun()
                else:
                    st.session_state.comensal_whatsapp = whatsapp
                    st.session_state.comensal_vista = "registro"
                    st.rerun()
    with col2:
        if st.button("Saltar", use_container_width=True):
            st.session_state.comensal_vista = "confirmado"
            st.rerun()

def _buscar_comensal(whatsapp):
    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT id_comensal, nombre, whatsapp
            FROM crm.comensal
            WHERE whatsapp = ?
        """, whatsapp)
        row = cursor.fetchone()
        conn.close()
        if row:
            return {'id': str(row[0]), 'nombre': row[1], 'whatsapp': row[2]}
        return None
    except Exception as e:
        st.error(f"Error: {e}")
        return None

def _asociar_comensal(id_comensal, id_comanda):
    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            UPDATE operacion.comanda
            SET id_comensal = ?
            WHERE id_comanda = ?
        """, id_comensal, id_comanda)
        cursor.execute("""
            INSERT INTO crm.comensal_visita (id_comensal, id_sucursal, id_comanda)
            VALUES (?, '00000000-0000-0000-0000-000000000020', ?)
        """, id_comensal, id_comanda)
        conn.commit()
        conn.close()
    except Exception as e:
        st.error(f"Error asociando comensal: {e}")

def _registro():
    mesa = st.session_state.comensal_mesa
    whatsapp = st.session_state.get("comensal_whatsapp", "")

    st.markdown(f"### Mesa {mesa['numero']} — Registro")
    st.markdown("<br>", unsafe_allow_html=True)

    nombre   = st.text_input("Tu nombre")
    autoriza = st.checkbox("Acepto recibir promociones por WhatsApp")

    st.markdown("<br>", unsafe_allow_html=True)

    if st.button("Registrarme →", use_container_width=True):
        if not nombre:
            st.warning("Ingresa tu nombre")
        else:
            comensal = _crear_comensal(nombre, whatsapp, autoriza)
            if comensal:
                _asociar_comensal(comensal['id'], mesa['comanda'])
                st.session_state.comensal_data = comensal
                st.session_state.comensal_vista = "confirmado"
                st.rerun()

def _crear_comensal(nombre, whatsapp, autoriza):
    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            INSERT INTO crm.comensal (nombre, whatsapp, autoriza_whatsapp)
            OUTPUT INSERTED.id_comensal
            VALUES (?, ?, ?)
        """, nombre, whatsapp, 1 if autoriza else 0)
        id_comensal = str(cursor.fetchone()[0])
        conn.commit()
        conn.close()
        return {'id': id_comensal, 'nombre': nombre, 'whatsapp': whatsapp}
    except Exception as e:
        st.error(f"Error registrando comensal: {e}")
        return None

def _confirmado():
    mesa     = st.session_state.comensal_mesa
    comensal = st.session_state.comensal_data

    st.markdown("<br>", unsafe_allow_html=True)
    if comensal:
        st.markdown(f"# 👋 Hola, {comensal['nombre']}!")
        st.markdown("*Bienvenido de nuevo a Mesa Angelópolis*")
    else:
        st.markdown("# 👋 Bienvenido a Mesa!")
        st.markdown("*Mesa Angelópolis*")

    st.markdown(f"### Mesa {mesa['numero']}")
    st.markdown("<br>", unsafe_allow_html=True)
    st.info("Tu mesero tomará tu orden en breve. ¡Disfruta tu visita!")

    st.markdown("<br>", unsafe_allow_html=True)
    if st.button("← Salir"):
        st.session_state.flujo = None
        st.session_state.comensal_vista = None
        st.session_state.comensal_mesa  = None
        st.session_state.comensal_data  = None
        st.rerun()