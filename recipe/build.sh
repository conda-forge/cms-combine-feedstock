#!/bin/bash
set -ex

# When cross-compiling, we cannot get the host python sitelib, only the build one
# But at least they will have the same version
Python_SITELIB=$PREFIX$(python3 -c "import sysconfig;p=sysconfig.get_path('purelib');print(p[p.rfind('/lib'):])")
# ROOT 6.42's ROOTConfig.cmake no longer provides VDT::VDT, so find_package(Vdt) fails, and
# vdt ships no CMake config of its own. Build without VDT, as upstream's CI does for ROOT master.
# GCC's speculative devirtualization in CascadeMinimizer emits a direct call to the inline
# RooCategory::isDerived(), expecting libRooFitCore (which owns the vtable) to export it. ROOT is
# built with -fvisibility-inlines-hidden, so it does not, and libHiggsAnalysisCombinedLimit.so
# fails to load on linux-64 with ROOT 6.42 (undefined symbol _ZNK11RooCategory9isDerivedEv).
if [[ "${target_platform}" == linux-* ]]; then
  export CXXFLAGS="${CXXFLAGS} -fno-devirtualize-speculatively"
fi
cmake ${CMAKE_ARGS} -DCMAKE_INSTALL_PYTHONDIR=$Python_SITELIB -DUSE_VDT=OFF -S HiggsAnalysis/CombinedLimit -B build
if [[ "${target_platform}" == "osx-arm64" && "${CONDA_BUILD_CROSS_COMPILATION}" == "1" ]]; then
  echo "Hack to use rootcling from BUILD_PREFIX"
  sed -i "s#/bin/cmake -E env .*/bin/rootcling#/bin/rootcling#" build/CMakeFiles/HiggsAnalysisCombinedLimit.dir/build.make
fi
cmake --build build --clean-first --parallel="${CPU_COUNT}"
cmake --install build
