# R6 — Cadastros Flutter

R6 implementa o shell visual dos módulos de perfil, clientes e funcionários.

## Navegação

Após autenticação, a aplicação apresenta:

- Início.
- Ordens de serviço, reutilizando a tela OCR existente.
- Clientes.
- Funcionários.
- Meu perfil.

Em celulares utiliza `NavigationBar`. Em telas com 900 px ou mais utiliza
`NavigationRail`. Não foi criado outro sistema de navegação ou autenticação.

## Dados locais

Clientes e funcionários demonstrativos são mantidos em memória. Os formulários
permitem editar os campos visualmente e exibem uma confirmação de que os dados
não foram enviados ao backend. Meu perfil e as imagens selecionadas também
permanecem locais nesta etapa.

## Estrutura

- `app_shell.dart`: navegação principal.
- `meu_perfil_screen.dart`: perfil pessoal e dados do ateliê.
- `clientes_screen.dart`: listagem, busca e estado vazio.
- `cadastro_cliente_screen.dart`: formulário adaptado a pessoa física ou jurídica.
- `detalhes_cliente_screen.dart`: consulta visual.
- `funcionarios_screen.dart`: listagem, busca e filtros.
- `cadastro_funcionario_screen.dart`: dados pessoais e profissionais.
- `detalhes_funcionario_screen.dart`: consulta visual.
- `cadastro_widgets.dart`: componentes reutilizáveis.
- `cadastros_models.dart`: registros locais preparados para futura integração.

## Especialidades

O catálogo inicial é apresentado como seleção múltipla e permite adicionar
uma especialidade personalizada. Uma especialidade selecionada pode ser marcada
como principal no formulário. Essas especialidades não representam permissões
nem cargos de acesso.

## Validações locais

O perfil valida nome e nome do ateliê. Cliente valida nome ou razão social,
CPF/CNPJ e telefone. Funcionário valida nome e telefone. As regras são visuais
e podem ser ampliadas na integração com os serviços reais.
