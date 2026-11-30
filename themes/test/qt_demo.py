#!/usr/bin/env python3
"""A Qt Widgets window (system PySide6 → qt6ct platform theme) for theme previews."""
import sys
from PySide6.QtWidgets import (QApplication, QWidget, QVBoxLayout, QHBoxLayout, QPushButton, QLineEdit, QCheckBox,
    QRadioButton, QSlider, QComboBox, QTabWidget, QGroupBox, QListWidget, QProgressBar, QLabel, QPlainTextEdit)
from PySide6.QtCore import Qt

app = QApplication(sys.argv)
w = QWidget(); w.setWindowTitle("Yohaku · Qt 6 (qt6ct)"); w.resize(1400, 900)
lay = QVBoxLayout(w)
tabs = QTabWidget(); lay.addWidget(tabs)
page = QWidget(); tabs.addTab(page, "General"); tabs.addTab(QWidget(), "Sound"); tabs.addTab(QWidget(), "Advanced")
v = QVBoxLayout(page)
v.addWidget(QLabel("Шрифт интерфейса: Geologica · platform theme: qt6ct"))
row = QHBoxLayout(); v.addLayout(row)
ok = QPushButton("Apply"); ok.setDefault(True); row.addWidget(ok); row.addWidget(QPushButton("Cancel"))
t = QPushButton("Toggle"); t.setCheckable(True); t.setChecked(True); row.addWidget(t); row.addStretch()
g = QGroupBox("Output"); v.addWidget(g); gl = QVBoxLayout(g)
gl.addWidget(QLineEdit("Анна Соколова")); c = QComboBox(); c.addItems(["Speakers · FiiO K7", "WH-1000XM5"]); gl.addWidget(c)
cb = QHBoxLayout(); gl.addLayout(cb)
a = QCheckBox("Check"); a.setChecked(True); cb.addWidget(a); cb.addWidget(QCheckBox("Off"))
r = QRadioButton("Radio A"); r.setChecked(True); cb.addWidget(r); cb.addWidget(QRadioButton("Radio B")); cb.addStretch()
s = QSlider(Qt.Horizontal); s.setValue(64); gl.addWidget(s)
p = QProgressBar(); p.setValue(38); gl.addWidget(p)
lst = QListWidget(); lst.addItems(["Telegram · 2m", "Steam · 1h", "Yohaku · 3h"]); lst.setCurrentRow(1); v.addWidget(lst)
te = QPlainTextEdit("fixed: Geist Mono 0123456789"); te.setFont(app.font()); v.addWidget(te)
w.show(); sys.exit(app.exec())
