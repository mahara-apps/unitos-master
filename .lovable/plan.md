# Casa 8 — Kelly volta a ser deslogada ao abrir o link do e-mail

## O que os registros mostram (somente leitura, Casa 8)

- O e-mail foi para a conta da Kelly `kvieirasza@gmail.com` (Manager, "Todos os clientes"). Ela tem uma segunda conta, `kellyvieiraa@hotmail.com`, que nunca entrou e não faz parte do workspace. Ela não é a causa, mas vale apagar ou ignorar.
- Às 15:23:11 (12:23 em Brasília), no iPhone/Safari: **login com senha concluído e, no mesmo segundo, um "sair" (logout)**. Depois disso a conta não tem mais nenhuma sessão ativa e não aparece nenhuma outra chamada dela. O login dela funciona; é o próprio app que a desconecta logo depois.
- O aviso foi criado às 15:19 e o e-mail saiu às 15:22. O envio está funcionando.
- Iline: está conectada normalmente. Nas tarefas criadas hoje por Ana (projeto "ALLINE | REDES SOCIAIS | JANEIRO"), os responsáveis foram Kelly, Lisy, Vinicius e a própria Ana. A Iline foi marcada só na mensagem do WhatsApp e não ficou como responsável de nenhuma tarefa. Ela também não tem tarefas atribuídas. Por isso o sino dela mostra só avisos antigos e "Minhas tarefas" fica vazia. Não é falha.

## Causa (confirmada no código)

O caminho de quem clica no link do e-mail sem estar logado:

```text
clica no link → app checa "quem é você?" → ninguém (guarda essa resposta por 60 s)
→ vai para o login → digita a senha → login OK
→ app reaproveita a resposta guardada "ninguém" (ainda dentro dos 60 s)
→ conclui que não há usuário → manda "sair" → sessão nova destruída
→ tela fica em "Preparando seu espaço…" / volta ao login
```

- `src/components/login-form.tsx` limpa só o cache de acesso do portal (`clearAccessCaches`), não o do usuário (`getCachedUser`, TTL 60 s em `src/lib/auth-cache.ts`).
- `src/routes/__root.tsx` só limpa o cache quando há troca de usuário. No primeiro login, sem usuário anterior, `isIdentityChange` retorna falso e nada é limpo.
- O gate `src/routes/_authenticated/route.tsx`, quando recebe "sem usuário", chama `supabase.auth.signOut()` global, e isso revoga a sessão recém-criada. É o logout registrado às 15:23:11.

Por isso o problema não aparece sempre: só acontece com quem abre um link estando deslogado e faz o login em menos de 60 segundos. É exatamente o fluxo de quem clica no e-mail.

## Correção (MASTER 1.4.97)

1. Ao fazer login com sucesso, descartar a resposta guardada de "quem é você" antes de seguir para a página do link.
2. Tratar o primeiro login (sem usuário anterior) também como mudança de identidade para esse cache, sem apagar o restante do app.
3. No gate, antes de concluir "sem usuário", reconsultar a sessão sem usar o cache. E nunca mandar um "sair" global a partir desse ponto: só redirecionar para o login.
4. Teste unitário reproduzindo a sequência: checagem sem sessão → login → navegação dentro de 60 s precisa reconhecer o usuário e não chamar logout.
5. Antes de corrigir, reproduzir no navegador do preview (abrir um link interno deslogado → entrar), confirmar o logout e, depois, confirmar que ele some.
6. MASTER-first: delta, `delta_version.txt` = `MASTER_RELEASE_VERSION`, `master:check`. Publicação e "Atualizar" na Casa 8 só com a sua autorização.

## Contorno até atualizar

Kelly: depois de clicar no link e cair no login, esperar cerca de 1 minuto antes de entrar, ou entrar primeiro pelo endereço principal e só depois clicar no link do e-mail.
