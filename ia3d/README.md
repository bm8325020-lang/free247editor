# IA de modelos 3D (nome provisório)

Pipeline próprio de geração 3D com modelos de pesos abertos, rodando em máquina nossa.

- Fase 1 (CPU, este servidor): texto -> imagem (modelo pequeno) -> 3D (TripoSR, MIT) -> GLB, com visualizador e histórico.
- Fase 2 (GPU grátis do Kaggle, via API): modelo de qualidade maior. Depende da conta e do token do Kaggle do usuário.
- Pendente: verificar licenças (nvdiffrast é só para pesquisa; licença do modelo de texto para imagem) antes de usar qualquer saída no jogo.
