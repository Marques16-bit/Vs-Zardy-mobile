# Vs Zardy Mobile — como compilar e instalar usando só o celular

## 1. Colocar o port no seu repositório (uma vez só)

Use o navegador do celular, abra o seu repositório no github.com (se a página ficar apertada, ative "Site para computador" no menu do navegador).

1. **Add file → Create new file**. No nome, digite exatamente `.github/workflows/build-apk.yml` (as barras criam as pastas). Cole o conteúdo do arquivo `build-apk.yml` e toque em **Commit changes**.
2. Repita para `.github/workflows/import-zip.yml` com o conteúdo do `import-zip.yml`.
3. **Add file → Upload files** e envie o `import-vszardy-mobile.zip` (o nome precisa começar com `import-`). **Commit changes**.
4. Aba **Actions**: o workflow **Importar ZIP** roda sozinho (cerca de 1 minuto), descompacta tudo no repositório e já dispara o **Build APK**.

> Se o botão "Run workflow" ou os workflows não aparecerem: Settings → Actions → General → deixe "Allow all actions" marcado e, em "Workflow permissions", escolha "Read and write permissions".

## 2. Baixar o APK

Quando o **Build APK** ficar verde (o primeiro leva de 30 a 60 min; os seguintes bem menos, por causa do cache):

- Link fixo, sempre com a versão mais nova:  
  `https://github.com/SEU_USUARIO/SEU_REPOSITORIO/releases/latest/download/VsZardy.apk`
- Ou: aba **Releases** → release **latest**.

Instalar: baixe o `VsZardy.apk`, abra e permita "instalar apps desconhecidos" para o navegador, se o Android pedir.

## 3. Atualizações (Fixes)

Cada vez que você mudar algo em `source/`, `assets/`, `art/`, `Project.xml` ou `tools/` o **Build APK** roda sozinho e troca a release **latest**.  
Para instalar, abra o APK novo **por cima do app que já está no celular**: ele é atualizado e mantém seus dados, porque:

- o pacote é sempre `com.vszardy.mobile` (não mude);
- o APK é assinado sempre com a mesma chave (`tools/signing/vszardy.keystore`);
- o número de versão (versionCode) aumenta sozinho a cada build.

Para mandar correções novas em lote, envie outro `import-qualquercoisa.zip` na raiz do repositório (mesmo procedimento do passo 3).

## 4. Se o build der erro (vermelho)

Abra a execução que falhou → toque em **Summary**: lá aparecem os primeiros erros e as últimas linhas do log. Copie esse texto e envie para quem está ajudando (o log completo também fica no artefato **build-log**).

## 5. O que está incluído

| Item | Onde fica |
|---|---|
| Hitbox desenhada por código (Classic: 4 faixas coloridas; Modern: zonas invisíveis nas setas) | `source/mobile/Hitbox.hx` |
| Toque nos menus (arrastar = rolar, deslizar de lado = esquerda/direita, tocar = escolher/aceitar) | `source/mobile/TouchInput.hx` + pequenos ajustes nos menus |
| Botão Voltar e botão Pausar | `source/mobile/MobileButton.hx` + `assets/shared/images/mobile/` |
| Menu **Mobile Settings** (Options): modo de controle Classic/Modern, opacidade da hitbox, opacidade do botão de pausa, vibração | `source/MobileOptions.hx`, `source/mobile/MobileSettings.hx` |
| Cópia dos arquivos de dados do APK para o aparelho (o Kade lê charts direto do disco) | `source/mobile/CopyState.hx` |
| Build e assinatura automáticos + link fixo de download | `.github/workflows/`, `tools/ci/` |

## 6. Limites desta primeira versão

- **Texturas ASTC/ETC2:** ainda não — ficam para o final, como combinado.
- **Shaders e botão de dodge:** este mod não tem, então não foram incluídos.
- **Modcharts Lua** (`modchart.lua`): desligados no celular (`ENABLE_LUA=0` em `tools/build.env`). Se o mod usar modchart, avise.
- **Vídeos MP4** (VLC): no celular o vídeo é pulado e o jogo segue.
- **Tela:** o jogo roda em 1280×720; em celulares mais compridos aparecem barras pretas nas laterais (a hitbox Classic usa a tela toda).
- **Primeira abertura:** aparece "Preparando arquivos..." por alguns segundos (cópia dos charts). Nas aberturas seguintes é instantâneo.

## 7. Ajustes rápidos

- Trocar versões do Haxe/Lime/NDK etc.: edite `tools/build.env`.
- Chave de assinatura só sua (mais segura): crie os *Secrets* `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` em Settings → Secrets and variables → Actions. **Depois de publicar com uma chave, nunca troque**, ou o Android recusa a atualização por cima.
- Os workflows antigos `windows.yml` e `superlinter.yml` do Kade rodam a cada push e não servem para o celular; pode apagá-los.
