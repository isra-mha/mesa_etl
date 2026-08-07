import bcrypt
import streamlit as st
from db import get_connection

def mostrar_mesero():
    if not st.session_state.usuario:
        _mostrar_form_login()
    elif st.session_state.vista == "nueva_comanda":
        from comanda import mostrar_nueva_comanda
        mostrar_nueva_comanda()
    elif st.session_state.vista == "comanda":
        from cobrar import mostrar_cobrar
        mostrar_cobrar()
    else:
        _mostrar_mesas()

def _mostrar_mesas():
    nombre = st.session_state.usuario['nombre']
    rol    = st.session_state.rol

    st.markdown(f"### 🍽️ Mesa — {nombre}")
    st.markdown(f"*{rol.capitalize()} · Mesa Angelópolis*")
    st.markdown("---")

    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT 
                m.id_mesa,
                m.numero,
                m.capacidad,
                CASE 
                    WHEN c.id_comanda IS NOT NULL THEN 'ocupada'
                    ELSE 'disponible'
                END AS estado,
                c.id_comanda,
                c.estado AS estado_comanda
            FROM operacion.mesa m
            LEFT JOIN operacion.comanda c 
                ON m.id_mesa = c.id_mesa 
                AND c.estado NOT IN ('cobrada', 'cerrada')
            WHERE m.id_sucursal = '00000000-0000-0000-0000-000000000020'
              AND m.activa = 1
            ORDER BY m.numero
        """)
        mesas = cursor.fetchall()
        conn.close()
    except Exception as e:
        st.error(f"Error cargando mesas: {e}")
        return

    st.markdown("#### Mesas")
    cols = st.columns(4)

    for i, mesa in enumerate(mesas):
        id_mesa, numero, capacidad, estado, id_comanda, estado_comanda = mesa
        col = cols[i % 4]

        with col:
            if estado == "disponible":
                st.markdown(
                    f'<div class="mesa-card">'
                    f'<strong>Mesa {numero}</strong><br>'
                    f'<small>👥 {capacidad} personas</small><br>'
                    f'<small>🟢 Disponible</small>'
                    f'</div>',
                    unsafe_allow_html=True
                )
                if st.button(f"Abrir", key=f"abrir_{numero}"):
                    st.session_state.mesa_seleccionada = {
                        'id': str(id_mesa),
                        'numero': numero
                    }
                    st.session_state.vista = "nueva_comanda"
                    st.rerun()
            else:
                st.markdown(
                    f'<div class="mesa-card-ocupada">'
                    f'<strong>Mesa {numero}</strong><br>'
                    f'<small>👥 {capacidad} personas</small><br>'
                    f'<small>🔴 {estado_comanda}</small>'
                    f'</div>',
                    unsafe_allow_html=True
                )
                if st.button(f"Ver", key=f"ver_{numero}"):
                    st.session_state.mesa_seleccionada = {
                        'id': str(id_mesa),
                        'numero': numero,
                        'comanda': str(id_comanda)
                    }
                    st.session_state.vista = "comanda"
                    st.rerun()

    st.markdown("---")
    if st.button("← Cerrar sesión"):
        st.session_state.usuario = None
        st.session_state.rol     = None
        st.session_state.flujo   = None
        st.rerun()

def _mostrar_form_login():
    st.markdown("<br>", unsafe_allow_html=True)
    st.markdown("# 🍽️ Mesa")
    st.markdown("### Acceso personal")
    st.markdown("<br>", unsafe_allow_html=True)

    email    = st.text_input("Correo electrónico")
    password = st.text_input("Contraseña", type="password")
    st.markdown("<br>", unsafe_allow_html=True)

    col1, col2 = st.columns([3, 1])
    with col1:
        if st.button("Entrar", use_container_width=True):
            usuario = _validar_credenciales(email, password)
            if usuario:
                st.session_state.usuario = usuario
                st.session_state.rol     = usuario['rol']
                st.rerun()
            else:
                st.error("Correo o contraseña incorrectos")
    with col2:
        if st.button("← Regresar", use_container_width=True):
            st.session_state.flujo = None
            st.rerun()

def _validar_credenciales(email, password):
    try:
        conn   = get_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT id_usuario, nombre, email, rol, password_hash
            FROM plataforma.usuario
            WHERE email = ? AND activo = 1
        """, email)
        row = cursor.fetchone()
        conn.close()

        if not row:
            return None

        # El hash bcrypt vive en la BD; la verificación se hace aquí,
        # nunca comparando el hash dentro del SQL.
        if not bcrypt.checkpw(password.encode("utf-8"), row[4].encode("utf-8")):
            return None

        return {
            'id':     str(row[0]),
            'nombre': row[1],
            'email':  row[2],
            'rol':    row[3]
        }
    except Exception as e:
        st.error(f"Error de BD: {e}")
        return None

