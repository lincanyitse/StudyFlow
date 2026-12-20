#pragma once

#include <windows.h>

#include <fstream>
#include <string>

inline void TraceBoot(const char* step) {
  char temp[MAX_PATH];
  DWORD len = GetTempPathA(MAX_PATH, temp);
  std::string path = (len ? std::string(temp, len) : std::string("C:\\Temp\\")) +
                     "studyflow_boot.log";
  std::ofstream out(path, std::ios::app);
  out << step << "\n";
}
