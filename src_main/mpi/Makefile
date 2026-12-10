# Independent MPI build: reuse the source Makefile rules with a private
# configuration, object/module/library directory, and executable.
SRC_DIR := $(abspath ..)
TOP := $(abspath $(SRC_DIR)/..)
CONFIG_FILE := $(TOP)/config/Mkinclude_mpi
TARGET := MAIN_cmf_mpi

include $(SRC_DIR)/Makefile
