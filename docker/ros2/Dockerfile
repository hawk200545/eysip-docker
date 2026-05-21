# https://hub.docker.com/_/ros
#FROM ros:galactic

# https://github.com/osrf/docker_images/blob/master/README.md#ros---1
# https://github.com/osrf/docker_images/blob/master/ros/galactic/ubuntu/focal/desktop/Dockerfile
FROM osrf/ros:galactic-desktop

ARG user_id=1000
ARG ros_ws=/home/user/dev_ws

ENV DEBIAN_FRONTEND=noninteractive

# Install packages.
RUN apt-get update && apt-get install -y \
    ros-${ROS_DISTRO}-gazebo-* \
    python-is-python3 \
    nano \
    less \
    xterm \
    xvfb \
    openbox \
    x11vnc \
    novnc \
    websockify \
    nodejs \
    npm \
    supervisor \
    libjansson-dev \
    libboost-dev \
    imagemagick \
    libtinyxml-dev \
    mercurial \
    build-essential \
    cmake \
    git \
    libjson-c-dev \
    libwebsockets-dev
#    && rm -rf /var/lib/apt/lists/*

# Install ttyd.
RUN git clone https://github.com/tsl0922/ttyd.git \
    && cmake -S ttyd -B ttyd/build \
    && cmake --build ttyd/build \
    && cmake --install ttyd/build \
    && rm -rf ttyd

# Install GzWeb for Gazebo Classic.
RUN git clone https://github.com/osrf/gzweb /opt/gzweb \
    && cd /opt/gzweb \
    && git checkout gzweb_1.4.1 \
    && . /usr/share/gazebo/setup.sh \
    && npm run deploy -- -m local \
    && chown -R ${user_id}:${user_id} /opt/gzweb

COPY gzweb-sim-only.css /tmp/gzweb-sim-only.css
RUN cat /tmp/gzweb-sim-only.css >> /opt/gzweb/http/client/style/gz3d.css \
    && rm /tmp/gzweb-sim-only.css

COPY start_gzweb.sh /usr/local/bin/start-gzweb
COPY gzserver-wrapper.sh /usr/local/bin/gzserver
COPY gazebo-wrapper.sh /usr/local/bin/gazebo
COPY start_rviz_stream.sh /usr/local/bin/start-rviz-stream
COPY rviz2-wrapper.sh /usr/local/bin/rviz2
RUN sed -i 's/\r$//' /usr/local/bin/start-gzweb /usr/local/bin/gzserver /usr/local/bin/gazebo \
    /usr/local/bin/start-rviz-stream /usr/local/bin/rviz2 \
    && chmod +x /usr/local/bin/start-gzweb /usr/local/bin/gzserver /usr/local/bin/gazebo \
    /usr/local/bin/start-rviz-stream /usr/local/bin/rviz2
RUN mv /opt/ros/${ROS_DISTRO}/bin/rviz2 /opt/ros/${ROS_DISTRO}/bin/rviz2.real \
    && cp /usr/local/bin/rviz2 /opt/ros/${ROS_DISTRO}/bin/rviz2

COPY rviz-novnc.html /tmp/rviz-novnc.html
RUN mkdir -p /opt/rviz-novnc \
    && cp /tmp/rviz-novnc.html /opt/rviz-novnc/index.html \
    && cp -a /usr/share/novnc/core /opt/rviz-novnc/core \
    && cp -a /usr/share/novnc/vendor /opt/rviz-novnc/vendor \
    && rm /tmp/rviz-novnc.html

COPY monaco-index.html /opt/monaco-web/index.html
COPY monaco-server.js /opt/monaco-web/server.js
RUN cd /opt/monaco-web \
    && npm init -y \
    && npm install monaco-editor \
    && cp -a node_modules/monaco-editor/min/vs ./vs \
    && chown -R ${user_id}:${user_id} /opt/monaco-web

COPY ros_entrypoint.sh /ros_entrypoint.sh
RUN sed -i 's/\r$//' /ros_entrypoint.sh \
    && chmod +x /ros_entrypoint.sh

COPY supervisord.conf /etc/supervisord.conf

# Switch to a non-root user.
RUN groupadd --gid ${user_id} user \
    && useradd -m --uid ${user_id} --gid ${user_id} --shell /bin/bash user \
    && mkdir -p /home/user/.ros /home/user/.gazebo /home/user/logs \
    && chown -R ${user_id}:${user_id} /home/user/.ros /home/user/.gazebo /home/user/logs
USER user

# Working directory
WORKDIR /home/user

# ENVs
ENV HOME=/home/user
ENV PATH="/home/user/.local/bin:${PATH}"
ENV DISPLAY=:98
ENV NO_AT_BRIDGE=1
ENV LIBGL_ALWAYS_SOFTWARE=1
ENV QT_X11_NO_MITSHM=1

# Force Python stdout and stderr streams to be unbuffered.
ENV PYTHONUNBUFFERED=1

RUN printf '%s\n' \
    '# ~/.bashrc: platform ROS environment for interactive and scripted shells.' \
    '' \
    'tc__exit_on_error=false' \
    'if shopt -po errexit > /dev/null; then' \
    '    tc__exit_on_error=true' \
    '    set +e' \
    'fi' \
    '' \
    'HISTCONTROL=ignoreboth' \
    'shopt -s histappend' \
    'HISTSIZE=1000' \
    'HISTFILESIZE=2000' \
    'shopt -s checkwinsize' \
    '' \
    'if [ -x /usr/bin/dircolors ]; then' \
    '    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"' \
    "    alias ls='ls --color=auto'" \
    "    alias grep='grep --color=auto'" \
    "    alias fgrep='fgrep --color=auto'" \
    "    alias egrep='egrep --color=auto'" \
    'fi' \
    "alias ll='ls -alF'" \
    "alias la='ls -A'" \
    "alias l='ls -CF'" \
    '' \
    'source /opt/ros/${ROS_DISTRO}/setup.bash' \
    'source /usr/share/colcon_cd/function/colcon_cd.sh' \
    "export _colcon_cd_root=${ros_ws}" \
    'export DISPLAY="${DISPLAY:-:98}"' \
    'export NO_AT_BRIDGE="${NO_AT_BRIDGE:-1}"' \
    'export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"' \
    'export QT_X11_NO_MITSHM="${QT_X11_NO_MITSHM:-1}"' \
    'unset WAYLAND_DISPLAY' \
    'export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/runtime-$(id -u)}"' \
    'mkdir -p "${XDG_RUNTIME_DIR}"' \
    'chmod 700 "${XDG_RUNTIME_DIR}" 2>/dev/null || true' \
    "if [ -f '${ros_ws}/install/setup.bash' ]; then" \
    "    source '${ros_ws}/install/setup.bash'" \
    'fi' \
    '' \
    'if [ -f ~/.bash_aliases ]; then' \
    '    . ~/.bash_aliases' \
    'fi' \
    '' \
    '# User custom environment. Add custom exports below this line.' \
    '' \
    'if [[ "${tc__exit_on_error}" == "true" ]]; then set -e; fi' \
    'unset tc__exit_on_error' \
    > ~/.bashrc

# This entrypoint is from base image.
# See https://github.com/osrf/docker_images/blob/master/ros/galactic/ubuntu/focal/ros-core/ros_entrypoint.sh
ENTRYPOINT ["/ros_entrypoint.sh"]

CMD ["supervisord", "-c", "/etc/supervisord.conf"]
