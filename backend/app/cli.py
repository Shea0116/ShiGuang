import argparse
import getpass
import re

from sqlalchemy import or_, select

from .database import SessionLocal
from .models import User
from .security import hash_password

USERNAME_PATTERN = re.compile(r"^[a-z0-9_.-]{3,64}$")


def create_user(username: str, password: str, email: str | None) -> None:
    username = username.strip().lower()
    email = email.strip().lower() if email else None
    if not USERNAME_PATTERN.fullmatch(username):
        raise SystemExit("用户名需为 3-64 位小写字母、数字、点、横线或下划线")
    if len(password) < 12:
        raise SystemExit("密码至少需要 12 位")

    with SessionLocal() as db:
        duplicate = db.scalar(
            select(User).where(
                or_(User.username == username, User.email == email)
                if email
                else User.username == username
            )
        )
        if duplicate is not None:
            raise SystemExit("用户名或邮箱已存在")
        user = User(
            username=username,
            email=email,
            password_hash=hash_password(password),
        )
        db.add(user)
        db.commit()
        print(f"已创建用户 {username} ({user.id})")


def main() -> None:
    parser = argparse.ArgumentParser(description="拾光（Luma）服务管理命令")
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("create-user", help="创建一个登录账户")
    create.add_argument("--username", required=True)
    create.add_argument("--email")
    create.add_argument(
        "--password",
        help="不传时安全地交互输入，避免密码进入 Shell 历史",
    )
    args = parser.parse_args()
    if args.command == "create-user":
        password = args.password
        if password is None:
            password = getpass.getpass("密码（至少 12 位）: ")
            confirmation = getpass.getpass("再次输入密码: ")
            if password != confirmation:
                raise SystemExit("两次输入的密码不一致")
        create_user(args.username, password, args.email)


if __name__ == "__main__":
    main()
