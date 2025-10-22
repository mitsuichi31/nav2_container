# ----------------------------------------------------
# ステージ1: ビルド環境 (ベースイメージと共通ツールの設定)
# ----------------------------------------------------

# ROS Jazzy は Ubuntu Noble (24.04) をベースとしています。
FROM osrf/ros:jazzy-desktop-full

# パッケージの対話的な設定を無効化
ARG DEBIAN_FRONTEND=noninteractive

# タイムゾーン設定の自動入力を回避
# ENV TZ=Asia/Tokyo

# 共通パッケージと開発ツールのインストール、および apt キャッシュのクリーンアップ
# ネットワークエラー対策として apt-get update にリトライ処理を追加
RUN for i in 1 2 3; do apt-get update -q && break || sleep 5; done && \
    apt-get upgrade -yq && \
    apt-get install -yq --no-install-recommends \
        # 基本ツール
        wget \
        curl \
        git \
        vim \
        sudo \
        net-tools \
        lsb-release \
        # 開発用
        build-essential \
        python3-pip \
        # ユーザー設定/環境設定用
        perl \
        locales \
        bash-completion \
        # ROS リポジトリ設定用
        software-properties-common && \
    # Ubuntu universe リポジトリの追加
    add-apt-repository universe && \
    # パッケージキャッシュを削除してイメージサイズを削減
    rm -rf /var/lib/apt/lists/*

# ----------------------------------------------------
# ステージ2: ユーザーとロケールの設定
# ----------------------------------------------------

# Add user account
ENV USER_NAME=user
ENV USER_PASS=user123
# ENV USER_UID=1000

# ユーザーの追加とsudo権限の設定
# RUN useradd -m -d /home/${USER_NAME} -u ${USER_UID} ${USER_NAME} \
RUN useradd -m -d /home/${USER_NAME} ${USER_NAME} \
        -p $(perl -e 'print crypt("${USER_PASS}", "${USER_PASS}"),"\n"') && \
    echo "${USER_NAME} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers && \
    # ロケールの生成と設定
    locale-gen en_US.UTF-8 && \
    update-locale LANG=en_US.UTF-8

# 非特権ユーザーに切り替え
USER ${USER_NAME}
WORKDIR /home/${USER_NAME}
ENV HOME=/home/${USER_NAME}
ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en LC_ALL=en_US.UTF-8

# ----------------------------------------------------
# ステージ3: ROS 2 パッケージのインストールと設定
# ----------------------------------------------------

ENV ROS_DISTRO=jazzy

# ROS 2パッケージのインストールとPythonライブラリのインストール
# user 権限で実行するため、apt コマンドに sudo を使用。
RUN sudo apt-get update && \
    sudo apt-get install -y --no-install-recommends \
        ros-${ROS_DISTRO}-desktop \
        # 必要に応じてパッケージを追加
        ros-${ROS_DISTRO}-navigation2 \
        ros-${ROS_DISTRO}-nav2-bringup \
        ros-${ROS_DISTRO}-rviz2 \
        ros-${ROS_DISTRO}-slam-toolbox \
        ros-${ROS_DISTRO}-teleop-twist-keyboard \
        ros-${ROS_DISTRO}-rmw-cyclonedds-cpp && \
    # apt パッケージキャッシュを再びクリーンアップ
    sudo rm -rf /var/lib/apt/lists/*

# ros-${ROS_DISTRO}-gazebo-ros-pkgs

# rosdep のセットアップ (ros-dev-tools は ros-${ROS_DISTRO}-desktop に含まれることが多い)
RUN rosdep update

# Python ライブラリのインストール
# RUN pip install transforms3d numpy-stl

# RMW を CycloneDDS に設定し、ROS のセットアップを .bashrc に追記
RUN echo "source /opt/ros/${ROS_DISTRO}/setup.bash" >> ~/.bashrc
RUN echo "export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp" >> ~/.bashrc

# ワークスペースの作成 (オプション: ソースコードをビルドする場合に必要)
RUN mkdir -p /home/${USER_NAME}/ros2_ws/src

# ----------------------------------------------------
# ステージ4: エントリーポイントの設定
# ----------------------------------------------------

# 絶対パスで entrypoint.sh を作成
RUN echo "#!/bin/bash" > /home/${USER_NAME}/entrypoint.sh
RUN echo "source /opt/ros/${ROS_DISTRO}/setup.bash" >> /home/${USER_NAME}/entrypoint.sh
# RUN echo "source /home/${USER_NAME}/ros2_ws/install/setup.bash" >> /home/${USER_NAME}/entrypoint.sh # ワークスペースのビルド後に再開
RUN echo "export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp" >> /home/${USER_NAME}/entrypoint.sh
RUN echo 'exec "$@"' >> /home/${USER_NAME}/entrypoint.sh

# 実行権限の設定
RUN chmod +x /home/${USER_NAME}/entrypoint.sh

# ENTRYPOINT と CMD の設定
ENTRYPOINT ["/home/user/entrypoint.sh"]

# デフォルトで bash を起動
CMD ["bash"]
