# 先在宿主机编译（建议 --static 静态链接）：
#   cjpm build
# 再构建镜像：
#   docker build -t {{packageName}} .
FROM archlinux:latest

WORKDIR /app
COPY target/release/bin/main /app/app
RUN chmod +x /app/app

EXPOSE 8080
ENTRYPOINT ["/app/app"]
