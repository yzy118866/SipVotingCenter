FROM erlang:21

WORKDIR /app

RUN curl -L -o rebar3 https://github.com/erlang/rebar3/releases/download/3.14.0/rebar3 && \
    chmod +x rebar3 && \
    ./rebar3 version

    COPY rebar.config .
    COPY config ./config
    COPY src ./src
    COPY priv ./priv
    COPY scripts ./scripts
    COPY . .

RUN ./rebar3 get-deps
RUN ./rebar3 compile

EXPOSE 5060-5083 9000-9100 4369

CMD ["/bin/bash"]
