import streamlit as st

def mostrar_login():
    st.markdown("<br>", unsafe_allow_html=True)
    st.markdown("# 🍽️ Mesa")
    st.markdown("### Bienvenido")
    st.markdown("<br>", unsafe_allow_html=True)

    col1, col2 = st.columns(2)

    with col1:
        if st.button("👨‍🍳  Soy personal", use_container_width=True):
            st.session_state.flujo = "mesero"
            st.rerun()

    with col2:
        if st.button("🪑  Soy comensal", use_container_width=True):
            st.session_state.flujo = "comensal"
            st.rerun()