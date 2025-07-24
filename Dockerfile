FROM erlang:21

WORKDIR /app

RUN curl -L -o rebar3 https://github.com/erlang/rebar3/releases/download/3.14.0/rebar3 && \
    chmod +x rebar3 && \
    ./rebar3 version

    COPY rebar.config .
    COPY . .

RUN rebar3 release

EXPOSE 5060-5083 9000-9100 4369

CMD ["/bin/bash"]
