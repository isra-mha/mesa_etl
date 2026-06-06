import streamlit as st
import sys
import os
sys.path.append(os.path.dirname(__file__))
from db import get_connection

def mostrar_mesero():
    if not st.session_state.usuario:
        _mostrar_form_login()
    else:
        st.markdown(f"# Hola, {st.session_state.usuario['nombre']} 👋")
        st.markdown(f"**Rol:** {st.session_state.rol}")
        st.markdown("<br>", unsafe_allow_html=True)
        if st.button("← Cerrar sesión"):
            st.session_state.usuario = None
            st.session_state.rol = None
            st.session_state.flujo = None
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
    SELECT id_usuario, nombre, email, rol
    FROM plataforma.usuario
    WHERE email = ? AND password_hash LIKE ? AND activo = 1
""", email, password)
        row = cursor.fetchone()
        conn.close()
        if row:
            return {
                'id':     str(row[0]),
                'nombre': row[1],
                'email':  row[2],
                'rol':    row[3]
            }
        return None
    except Exception as e:
        st.error(f"Error de BD: {e}")
        return None