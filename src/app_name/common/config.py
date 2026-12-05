"""Module used to interact with the configuration."""

# Standard Library
from datetime import UTC, datetime
from os import environ
from pathlib import Path
from typing import Any

# Third-party
from dotenv import load_dotenv

# Local Application
from app_name.common.path_translator import to_path

load_dotenv(".env", override=True)


def to_bool(variable: str) -> bool:
    """Ensure that environment variable is a boolean.

    Args:
        variable (str): environment variable string value.

    Returns:
        bool: environment variable boolean value.
    """
    return variable.casefold() in {"true", "t", "1"}


_RAISE = object()


def to_float(value: str, default: Any = _RAISE) -> Any:
    """Convert a string to a finite float.

    Args:
        value (str): string value.
        default (Any, optional): value returned if the conversion fails. Raise an exception if not given.

    Returns:
        Any: float value, or default if the conversion fails.

    Raises:
        Exception: if the conversion fails and no default is given.
    """
    try:
        number = float(value)
    except ValueError:
        number = None

    # NaN is the only value not equal to itself
    if number is None or abs(number) == float("inf") or number != number:  # noqa: PLR0124
        if default is not _RAISE:
            return default
        print(f"ValueError: {value} cast to float failed")
        message = f"Invalid float value: '{value}'"
        raise Exception(message)

    return number


def to_int(value: str, default: Any = _RAISE) -> Any:
    """Convert a string to an integer, accepting integral floats such as "10.0".

    Args:
        value (str): string value.
        default (Any, optional): value returned if the conversion fails. Raise an exception if not given.

    Returns:
        Any: integer value, or default if the conversion fails.

    Raises:
        Exception: if the conversion fails and no default is given.
    """
    number = to_float(value, default=None)
    if number is None or not number.is_integer():
        if default is not _RAISE:
            return default
        print(f"ValueError: {value} cast to int failed")
        message = f"Invalid integer value: '{value}'"
        raise Exception(message)

    return int(number)


# ---------------------------------------------------------------------------- #
#               ------- Config ------
# ---------------------------------------------------------------------------- #
class Config:
    """Class specifying attributes and methods related to the configuration."""

    def __init__(self, app_env: str, run_date: datetime) -> None:
        """Initialize class.

        Args:
            app_env (str): application environment.
            run_date (datetime): application run date.
        """
        name = "app-name"

        # Logging
        self.amqp = AMQPConfig()
        self.cloudevents = CloudEventsConfig()
        self.log = LogConfig(name, app_env, run_date)

        # Debug
        self.debug = DebugConfig()

        # Application
        self.app = AppConfig(name, run_date)
        self.database = DatabaseConfig()

    def get_config_class(self, class_name: str, default: Any) -> Any:
        """Get class.

        Args:
            class_name (str): class name.
            default (Any): value to return if class instance not found.

        Returns:
            Any: configuration instance.
        """
        return getattr(self, class_name, default)

    def get_config_value(self, class_name: str, attribute: str, default: Any) -> Any:
        """Get attribute.

        Args:
            class_name (str): class name.
            attribute (str): attribute name.
            default (Any): value to return if attribute not found.

        Returns:
            Any: configuration attribute.

        Raises:
            ValueError: if the config class is not found.
        """
        config_class = getattr(self, class_name, None)
        if config_class is None:
            message = f"Config class '{class_name}' not found"
            raise ValueError(message)

        return getattr(config_class, attribute, default)


# ---------------------------------------------------------------------------- #
#               ------- Application Config ------
# ---------------------------------------------------------------------------- #
class AppConfig:
    """Class specifying attributes and methods related to the application configuration."""

    def __init__(self, name: str, run_date: datetime) -> None:
        """Initialize class.

        Args:
            name (str): application name.
            run_date (datetime): application run date.
        """
        self.name = name
        self.run_date = run_date

        # Directories and files
        self.input_path = to_path(environ.get("INPUT_PATH", default="/app/input"))
        self.output_path = to_path(environ.get("OUTPUT_PATH", default="/app/output"), exists=False)

        self.output_path.mkdir(parents=True, exist_ok=True)

        config_path = environ.get("CONFIG_PATH", default="")
        if not config_path:
            self.config_path = self.input_path.joinpath("config")
        else:
            self.config_path = to_path(config_path)

    def get_filepath(self, key: str, file: str, root_path: Path | None = None) -> Path:
        """Get file path.

        Build path based on root path if not specified.

        Args:
            key (str): environment variable name.
            file (str): file name.
            root_path (Path | None, optional): root directory path. Defaults to None.

        Returns:
            Path: file path.

        Raises:
            FileNotFoundError: if the file or directory does not exist.
        """
        if root_path is None:
            root_path = self.config_path

        path_str = environ.get(key, default="")
        if not path_str:
            path = root_path.joinpath(file)
            if not path.exists():
                message = f"No such file or directory: {path_str}"
                raise FileNotFoundError(message)
        else:
            path = to_path(path_str)

        return path


# ---------------------------------------------------------------------------- #
#               ------- Database Config ------
# ---------------------------------------------------------------------------- #
class DatabaseConfig:
    """Class specifying attributes and methods related to the database configuration."""

    def __init__(self) -> None:
        """Initialize class."""
        # Type
        # Options: oracle, postgres
        self.type = environ.get("DATABASE_TYPE", default="oracle")

        # Common
        self.username = environ.get("DATABASE_USERNAME", default="")
        self.password = environ.get("DATABASE_PASSWORD", default="")
        self.schema = environ.get("DATABASE_SCHEMA", default="")

        match self.type:
            case "oracle":
                self.mode = environ.get("DATABASE_MODE", default="thin")
                self.alias = environ.get("DATABASE_ALIAS", default="")

                # Oracle - TNS
                self.tns = to_bool(environ.get("DATABASE_TNS", default="true"))
                self.tns_path = to_path(environ.get("DATABASE_TNS_PATH", default="/app/input/database/tns"))
                self.tns_alias = environ.get("DATABASE_TNS_ALIAS", default="")

            case "postgres":
                self.name = environ.get("DATABASE_NAME", default="")
                self.host = environ.get("DATABASE_HOST", default="")
                self.port = to_int(environ.get("DATABASE_PORT", default="5432"))

        # Error logic
        self.stop_on_error = to_bool(environ.get("DATABASE_STOP_ON_ERROR", default="true"))

        # Retry logic
        self.retry_max = to_int(environ.get("DATABASE_RETRY_MAX", default="3"))
        self.retry_delay = to_int(environ.get("DATABASE_RETRY_DELAY", default="5"))


# ---------------------------------------------------------------------------- #
#               ------- Log Config ------
# ---------------------------------------------------------------------------- #
class LogConfig:
    """Class specifying attributes and methods related to the log configuration."""

    def __init__(self, name: str, app_env: str, run_date: datetime) -> None:
        """Initialize class.

        Args:
            name (str): application name.
            app_env (str): application environment.
            run_date (datetime): application run date.
        """
        self.name = name
        self.app_env = app_env

        self.level = environ.get("LOG_LEVEL", default="INFO")

        # Handlers
        self.to_file = to_bool(environ.get("LOG_TO_FILE", default="false"))
        self.to_amqp = to_bool(environ.get("LOG_TO_AMQP", default="false"))
        self.print = to_bool(environ.get("LOG_PRINT", default="false"))

        # Formatters
        self.cloudevents = to_bool(environ.get("LOG_CLOUDEVENTS", default="true"))
        self.color = to_bool(environ.get("LOG_COLOR", default="true"))
        self.json = to_bool(environ.get("LOG_JSON", default="false"))
        self.pretty = to_bool(environ.get("LOG_JSON_PRETTY", default="false"))

        # File mode
        if self.to_file:
            self.path = to_path(environ.get("LOG_PATH", default="log"))
            self.path.mkdir(parents=True, exist_ok=True)
            self.file_path = self.path.joinpath(f"{run_date.strftime('%Y-%m-%dT%H%M%S')}.log")

        # Extra fields
        general_fields = {"user_id", "csv", "wait"}
        database_fields = {"database_type", "database_mode", "table", "record"}

        self.extra_fields = general_fields | database_fields


# ---------------------------------------------------------------------------- #
#               ------- AMQP Config ------
# ---------------------------------------------------------------------------- #
class AMQPConfig:
    """Class specifying attributes and methods related to the AMQP protocol."""

    def __init__(self) -> None:
        """Initialize class."""
        # Required
        self.hostname = environ.get("AMQP_HOSTNAME", default="localhost")
        self.port = to_int(environ.get("AMQP_PORT", default="5672"))
        self.username = environ.get("AMQP_USERNAME", default="guest")
        self.password = environ.get("AMQP_PASSWORD", default="guest")

        self.exchange = environ.get("AMQP_EXCHANGE", default="")
        self.exchange_type = environ.get("AMQP_EXCHANGE_TYPE", default="topic")
        self.routing_key = environ.get("AMQP_ROUTING_KEY", default="#")

        # Connection settings
        self.virtual_host = environ.get("AMQP_VIRTUAL_HOST", default="/")

        # Connection reliability
        self.heartbeat = to_int(environ.get("AMQP_HEARTBEAT", default="600"))
        self.connection_attempts = to_int(environ.get("AMQP_CONNECTION_ATTEMPTS", default="3"))
        self.retry_delay = to_int(environ.get("AMQP_RETRY_DELAY", default="2"))
        self.socket_timeout = to_int(environ.get("AMQP_SOCKET_TIMEOUT", default="10"))
        self.blocked_connection_timeout = to_int(environ.get("AMQP_BLOCKED_CONNECTION_TIMEOUT", default="300"))

        # Publishing
        self.exchange_durable = to_bool(environ.get("AMQP_EXCHANGE_DURABLE", default="true"))
        self.message_persistent = to_bool(environ.get("AMQP_MESSAGE_PERSISTENT", default="true"))

        # Circuit breaker pattern
        self.max_failed_messages = to_int(environ.get("AMQP_MAX_FAILED_MESSAGES", default="10"))


# ---------------------------------------------------------------------------- #
#               ------- CloudEvents Config ------
# ---------------------------------------------------------------------------- #
class CloudEventsConfig:
    """Class specifying attributes and methods related to the CloudEvents specification."""

    def __init__(self) -> None:
        """Initialize class."""
        # Required
        self.spec_version = environ.get("CLOUDEVENTS_SPEC_VERSION", default="1.0")
        self.type = environ.get("CLOUDEVENTS_TYPE", default="com.customer-name.app_name.v1")

        # Optional
        self.data_content_type = environ.get("CLOUDEVENTS_DATA_CONTENT_TYPE", default="application/json")


# ---------------------------------------------------------------------------- #
#               ------- Debug Config ------
# ---------------------------------------------------------------------------- #
class DebugConfig:
    """Class specifying attributes and methods related to application debugging using debugpy."""

    def __init__(self) -> None:
        """Initialize class."""
        self.debug = to_bool(environ.get("DEBUGPY", default="false"))

        self.host = environ.get("DEBUGPY_HOST", default="localhost")
        self.port = to_int(environ.get("DEBUGPY_PORT", default="5678"))
        self.wait = to_bool(environ.get("DEBUGPY_WAIT", default="true"))


# ---------------------------------------------------------------------------- #
#               ------- Development Config ------
# ---------------------------------------------------------------------------- #
class DevConfig(Config):
    """Class specifying attributes and methods related to the development environment configuration."""

    def __init__(self) -> None:
        """Initialize class."""
        # Custom date specifically to tweak run date and trigger certain behaviors
        run_date_env = environ.get("RUN_DATE", default="")
        run_date = datetime.strptime(run_date_env, "%Y-%m-%d").astimezone(UTC) if run_date_env else datetime.now(UTC)

        super().__init__("development", run_date)


# ---------------------------------------------------------------------------- #
#               ------- Production Config ------
# ---------------------------------------------------------------------------- #
class ProdConfig(Config):
    """Class specifying attributes and methods related to the production environment configuration."""

    def __init__(self) -> None:
        """Initialize class."""
        run_date = datetime.now(UTC)

        super().__init__("production", run_date)


# Global
_config_instance = None


def set_config(config: Config) -> None:
    """Set global instance.

    Args:
        config (Config): configuration instance.
    """
    global _config_instance
    _config_instance = config


def get_config() -> Config:
    """Get global instance, instantiate it if None.

    Returns:
        Config: config instance, whether ProdConfig or DevConfig.
    """
    global _config_instance
    if _config_instance is None:
        _config_instance = ProdConfig()
    return _config_instance


def get_config_class(class_name: str, default: Any = None) -> Any:
    """Get class.

    Args:
        class_name (str): class name.
        default (Any, optional): value to return if class instance not found. Defaults to None.

    Returns:
        Any: configuration class instance.
    """
    return get_config().get_config_class(class_name, default)


def get_config_value(class_name: str, attribute: str, default: Any = None) -> Any:
    """Get attribute.

    Args:
        class_name (str): class name.
        attribute (str): attribute name.
        default (Any, optional): value to return if attribute not found. Defaults to None.

    Returns:
        Any: configuration class attribute.
    """
    return get_config().get_config_value(class_name, attribute, default)
