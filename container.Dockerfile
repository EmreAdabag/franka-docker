# container.Dockerfile
ARG BASE_IMAGE=osrf/ros:noetic-desktop-full
FROM ${BASE_IMAGE}

SHELL ["/bin/bash", "-c"]

USER root

ENV HOME=/root
ENV DEBIAN_FRONTEND=noninteractive
ENV TERM=linux
ENV TZ=America/Chicago

# Base deps
RUN apt-get -y update \
 && apt-get -y install \
      python3-pip vim wget curl software-properties-common doxygen git \
      libglew-dev libassimp-dev libboost-all-dev libgtk-3-dev libglfw3-dev \
      libavdevice-dev libavcodec-dev libeigen3-dev libxxf86vm-dev libembree-dev \
      cmake \
 && rm -rf /var/lib/apt/lists/*

### SPECIFIC TO FRANKA CONTROL ###

# Add ROS to bashrc so it's always sourced
RUN echo "source /opt/ros/noetic/setup.sh" >> /root/.bashrc

# Install ROS dependencies
RUN apt-get update \
 && apt-get install -y python3-rosdep python3-rosinstall python3-wstool build-essential \
 && rosdep update

# Build libfranka from source (binary install version is incompatible with our hardware)
RUN cd ~ \
 && git clone --recurse-submodules https://github.com/frankarobotics/libfranka.git \
 && cd libfranka \
 && git checkout 0.13.0 \
 && git submodule update \
 && mkdir build && cd build \
 && cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=/opt/openrobots/lib/cmake -DBUILD_TESTS=OFF .. \
 && make \
 && cpack -G DEB \
 && dpkg -i libfranka*.deb

# Export LIBFRANKA build path
ENV LIBFRANKA_BUILD_PATH="/root/libfranka/build"

# Install moveit and controllers
RUN apt-get install -y ros-noetic-moveit ros-noetic-ros-controllers ros-noetic-combined-robot-hw


# create catkin workspace
RUN mkdir -p ~/franka_ws/src \
 && cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && catkin_init_workspace src

# Build robot description
RUN cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && git clone https://github.com/justagist/franka_panda_description.git src/franka_panda_description \
 && cd src/franka_panda_description && mkdir build && cd build \
 && cmake .. \
 && make && make install

# Build panda moveit config 0.7.5
RUN cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && git clone -b 0.7.5 https://github.com/ros-planning/panda_moveit_config.git src/panda_moveit_config
 
# Build franka-ros from source (must be 0.7.1 for compatibility with franka_ros_interface)
RUN cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && git clone --recursive https://github.com/frankarobotics/franka_ros src/franka_ros \
 && cd src/franka_ros \
 && git checkout 0.7.1 \
 && echo "source ~/franka_ws/devel/setup.bash" >> /root/.bashrc
 
# Build franka_ros_interface
RUN cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && git clone -b v0.7.1-dev https://github.com/justagist/franka_ros_interface src/franka_ros_interface
 
# Build
RUN cd ~/franka_ws \
 && source /opt/ros/noetic/setup.sh \
 && rosdep install --from-paths src --ignore-src --rosdistro noetic -y --skip-keys libfranka \
 && catkin_make -DCMAKE_BUILD_TYPE=Release -DFranka_DIR:PATH=${LIBFRANKA_BUILD_PATH} \
 && cp src/franka_ros_interface/franka.sh .

# Install panda_robot
RUN pip install panda-robot future numpy==1.21 rospy-message-converter

### END SPECIFIC TO FRANKA CONTROL ###

# Copy entrypoint and mark executable
COPY ./entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR /root

ENTRYPOINT ["/entrypoint.sh"]
