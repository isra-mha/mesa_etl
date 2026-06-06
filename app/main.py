import streamlit as st
import login
import mesero
import comensal
import styles

st.set_page_config(
    page_title="Mesa",
    page_icon="🍽️",
    layout="centered"
)

styles.aplicar_estilos()

if "usuario" not in st.session_state:
    st.session_state.usuario = None
if "rol" not in st.session_state:
    st.session_state.rol = None
if "flujo" not in st.session_state:
    st.session_state.flujo = None
if "mesa_seleccionada" not in st.session_state:
    st.session_state.mesa_seleccionada = None
if "vista" not in st.session_state:
    st.session_state.vista = None

if st.session_state.flujo is None:
    login.mostrar_login()
elif st.session_state.flujo == "mesero":
    mesero.mostrar_mesero()
elif st.session_state.flujo == "comensal":
    comensal.mostrar_comensal()