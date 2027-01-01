// LiveNiro fixture: Qt 6 Widgets + CMake. A small task board: type a task, press Add.
#include <QApplication>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QProgressBar>
#include <QPushButton>
#include <QTimer>
#include <QVBoxLayout>
#include <QWidget>

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    QWidget window;
    window.setWindowTitle("LiveNiro Qt Tasks");
    window.resize(640, 420);
    window.setStyleSheet(
        "QWidget { background: #f6f7f9; color: #0b0c0f; font-size: 15px; }"
        "QLineEdit, QListWidget { background: #ffffff; border: 1px solid #dcdfe6; border-radius: 10px; padding: 8px; }"
        "QLineEdit:focus { border: 1px solid #3d7bff; }"
        "QListWidget::item { padding: 6px 4px; border-bottom: 1px solid #eef0f3; }"
        "QPushButton { background: #0b0c0f; color: #ffffff; border: none; border-radius: 10px; padding: 9px 20px; font-weight: 600; }"
        "QProgressBar { background: #e7e9ee; border: none; border-radius: 4px; max-height: 8px; color: transparent; }"
        "QProgressBar::chunk { background: #3d7bff; border-radius: 4px; }");

    auto *title = new QLabel("<span style='font-size:22px; font-weight:600'>Sprint board</span>");
    auto *input = new QLineEdit;
    input->setPlaceholderText("New task...");
    auto *add = new QPushButton("Add");
    auto *list = new QListWidget;
    list->addItems({"Design the login screen", "Write the README", "Record the demo"});
    auto *progress = new QProgressBar;
    progress->setRange(0, 100);

    auto *row = new QHBoxLayout;
    row->addWidget(input);
    row->addWidget(add);
    auto *layout = new QVBoxLayout(&window);
    layout->setContentsMargins(24, 20, 24, 20);
    layout->addWidget(title);
    layout->addLayout(row);
    layout->addWidget(list);
    layout->addWidget(progress);

    auto addTask = [&] {
        if (input->text().trimmed().isEmpty()) return;
        list->addItem(input->text());
        input->clear();
    };
    QObject::connect(add, &QPushButton::clicked, addTask);
    QObject::connect(input, &QLineEdit::returnPressed, addTask);

    QTimer timer;
    QObject::connect(&timer, &QTimer::timeout, [&] { progress->setValue((progress->value() + 1) % 101); });
    timer.start(40);

    window.show();
    return app.exec();
}
