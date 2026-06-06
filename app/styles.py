import streamlit as st

def aplicar_estilos():
    st.markdown("""
        <style>
        @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600&display=swap');

        html, body, [class*="css"] {
            font-family: 'Inter', sans-serif;
        }

        /* Botones principales */
        .stButton > button {
            background-color: #5C6B3A;
            color: white;
            border: none;
            border-radius: 8px;
            padding: 0.6rem 1.2rem;
            font-family: 'Inter', sans-serif;
            font-weight: 500;
            font-size: 0.95rem;
            transition: background-color 0.2s ease;
        }
        .stButton > button:hover {
            background-color: #4A5630;
            color: white;
        }

        /* Inputs */
        .stTextInput > div > div > input {
            border-radius: 8px;
            border: 1px solid #D6D0C4;
            font-family: 'Inter', sans-serif;
        }

        /* Cards simuladas */
        .mesa-card {
            background-color: #F0EDE6;
            border-radius: 12px;
            padding: 1.2rem;
            margin-bottom: 1rem;
            border: 1px solid #E0DAD0;
        }

        .mesa-card-ocupada {
            background-color: #F5EFE6;
            border-left: 4px solid #5C6B3A;
            border-radius: 12px;
            padding: 1.2rem;
            margin-bottom: 1rem;
        }

        /* Título principal */
        h1 {
            font-weight: 600;
            letter-spacing: -0.5px;
            color: #1C1C1C;
        }

        /* Subtítulos */
        h2, h3 {
            font-weight: 500;
            color: #3A3A3A;
        }

        /* Ocultar elementos de Streamlit que no queremos */
        #MainMenu {visibility: hidden;}
        footer {visibility: hidden;}
        header {visibility: hidden;}
        </style>
    """, unsafe_allow_html=True)