# build fish for Termux + bionilux

用 GitHub Actions 编译一个 **aarch64 / glibc / 动态链接** 的 fish。

为什么必须是动态链接：bionilux 通过 `LD_PRELOAD=libbionilux_preload.so` 拦截 `execve`。
静态链接（官方 release 的 `fish-4.9.3-linux-aarch64/x86_64.tar.xz` 都是静态的）不会加载
preload，所以子进程不会被重路由。动态链接的 fish 才会被注入，效果和 glibc bash 完全一致。

另外，编译时把 PCRE2 静态打进二进制，这样设备上不需要装 `libpcre2`。

## 文件

```
.github/workflows/build-fish.yml         # 主方案：ubuntu-24.04-arm 原生编译
.github/workflows/build-fish-cross.yml   # 备选：x86_64 + cross 交叉编译（arm runner 不可用时）
```

## 用法

1. 在 GitHub 新建一个仓库（**public**，arm64 runner 免费；private 会计费）。
2. 把本目录内容推到仓库：

   ```sh
   cd fish-build
   git init -b main
   git add .
   git commit -m "build fish for termux (dynamic glibc)"
   git remote add origin https://github.com/<you>/<repo>.git
   git push -u origin main
   ```

   网络不通时可以用你之前的代理前缀，例如：

   ```sh
   git remote add origin https://v4.gh-proxy.org/https://github.com/<you>/<repo>.git
   ```

3. 打开仓库 → **Actions** → 选择 `build fish (aarch64, dynamic glibc)` → **Run workflow**。
4. 等几分钟，任务完成后在该次 run 页面底部下载 artifact
   `fish-4.9.3-aarch64-glibc`（是一个 tar.xz + SHA256SUMS）。

   > artifact 需要登录 GitHub 才能下载。装了 `gh` 的话：
   > `pkg install gh && gh auth login && gh run download -n fish-4.9.3-aarch64-glibc`

   如果不想登录下载，可以推一个 `fish-` 开头的 tag，workflow 会自动把产物发到 Release：

   ```sh
   git tag fish-4.9.3
   git push origin fish-4.9.3
   ```

   然后从仓库的 **Releases** 页面直接下载 tar.xz（无需登录）。

## 装到设备

```sh
cd ~/Downloads            # 放 tar.xz 的目录
sha256sum -c SHA256SUMS   # 可选
tar -xJf fish-4.9.3-aarch64-glibc.tar.xz -C "$PREFIX/glibc/bin"
chmod +x "$PREFIX/glibc/bin/fish" "$PREFIX/glibc/bin/fish_indent" "$PREFIX/glibc/bin/fish_key_reader"

"$PREFIX/glibc/bin/fish" -N -c 'echo $version'   # 应输出 4.9.3
```

把 `$PREFIX/bin/bioniluxs` 换成 fish 入口：

```sh
#!/data/data/com.termux/files/usr/bin/sh
: "${PREFIX:=/data/data/com.termux/files/usr}"
exec "$PREFIX/bin/bionilux" "$PREFIX/glibc/bin/fish" "$@"
```

## 验证重路由生效

```sh
bioniluxs -c 'echo LD=$LD_PRELOAD'    # 必须非空
bioniluxs -c './sb.sh'                # sb.sh 首行 #!/bin/bash，应该能跑
```

能打印出 `LD_PRELOAD=/…/libbionilux_preload.so` 且 `#!/bin/bash` 脚本正常运行，
就说明「每个子进程都经过 bionilux」这条属性回来了。

## 注意

- 主 workflow 用的是 `ubuntu-24.04-arm`（glibc 2.39）。设备上的 glibc 是 2.44，向下兼容，
  没问题。如果 runner 标签不可用，改用 `ubuntu-22.04-arm` 或 `build-fish-cross.yml`。
- artifact 默认保留 90 天，过期后重新跑一次即可。
- 之前发现 bionilux 会吞掉第一个参数里的 `-n/-d/-h/--version`；fish 的
  `fish -n script.fish`（只做语法检查）会被当成执行，请改用 `--no-execute`。
- 官方 release 的 x86_64 包是 static-pie，bionilux 会直接报
  `unsupported: x86_64 static/bionic`，不要用它。
